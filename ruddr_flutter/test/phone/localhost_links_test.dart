import 'dart:async';

import 'package:flutter/services.dart' show MethodCall;
import 'package:flutter_inappwebview_android/flutter_inappwebview_android.dart'
    show AndroidInAppWebViewPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/out_of_reach.dart'
    show serverAddressProvider;
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../shell/live_pages_test.dart' show openEach;
import '../shell/waits_for_test.dart' show faceSays;
import '../support/app.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/webview.dart';
import 'live_page_test.dart' show flutterTesting, syncDemo;

// On the phone, a desktop's localhost link opens the desktop's page
// through the server's proxy (S375, A254; SPEC §14): every web view of the
// app sends loopback's hosts there, at the server's own host, and every
// other host direct, as before, the app's own pages too; the proxy asks a
// view for the paired token, which the app gives the proxy alone.

/// Starts the app on the phone on [backend], its build naming its server
/// at [server], on the app's own web side over the plugin, and shows Design
/// pages.
Future<void> showDesignPagesAt(
  WidgetTester tester,
  FakeBackend backend, {
  required Uri server,
}) async {
  await startPhoneWithPage(
    tester,
    backend,
    null,
    overrides: [serverAddressProvider.overrideWithValue(server)],
  );
  await showChat(tester, PagesPage.chat.id);
}

void main() {
  group("Given Design pages on the phone, on Android's web view, its server at pc.tailnet.ts.net reading its proxy for localhost at 8743, "
      'and paired with the token "paired-token",', () {
    late FakeBackend backend;

    setUp(() {
      backend = artifactBackend()
        ..machine = const Machine(proxyPort: 8743)
        ..pairedToken = 'paired-token';
    });

    testWidgets(
      'when the app starts, '
      "then every web view sends localhost's hosts to the proxy, at the server's own host.",
      (tester) async {
        AndroidWebViewCreation().answer(tester);
        final proxies = answerProxyController();

        await showDesignPagesAt(
          tester,
          backend,
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );

        expect(overrideOf(proxies.last)?.proxies, [
          'http://pc.tailnet.ts.net:8743',
        ]);
      },
    );

    testWidgets('when the app starts, '
        'then every web view sends every other host direct, as before.', (
      tester,
    ) async {
      AndroidWebViewCreation().answer(tester);
      final proxies = answerProxyController();

      await showDesignPagesAt(
        tester,
        backend,
        server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
      );

      expect(overrideOf(proxies.last)?.bypass, ['*', '<-loopback>']);
    });

    testWidgets('when the sync demo at localhost:5173 opens, '
        'then its view loads it at its own address, as the desktop does.', (
      tester,
    ) async {
      final view = AndroidWebViewCreation()..answer(tester);
      answerProxyController();
      await showDesignPagesAt(
        tester,
        backend,
        server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
      );

      await openEach(tester, [syncDemo]);

      expect(view.loadsAsked, [syncDemo]);
    });

    testWidgets(
      'when the sync demo opens and the proxy asks its view for a key, '
      'then the view gives it the paired token.',
      (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);
        answerProxyController();
        await showDesignPagesAt(
          tester,
          backend,
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );
        await openEach(tester, [syncDemo]);

        final answer = await view.asksKey(
          tester,
          host: 'pc.tailnet.ts.net',
          realm: 'Ruddr',
          asked: 1,
        );

        expect(answer, {
          'action': 1,
          'username': 'ruddr',
          'password': 'paired-token',
          'permanentPersistence': false,
        });
      },
    );

    testWidgets(
      'when the proxy asks the sync demo\'s view again, as it refused the token, '
      'then the view gives up, sending the token no more.',
      (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);
        answerProxyController();
        await showDesignPagesAt(
          tester,
          backend,
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );
        await openEach(tester, [syncDemo]);

        final answer = await view.asksKey(
          tester,
          host: 'pc.tailnet.ts.net',
          realm: 'Ruddr',
          asked: 2,
        );

        expect(answer, {
          'action': 0,
          'username': '',
          'password': '',
          'permanentPersistence': false,
        });
      },
    );

    testWidgets(
      'when the Flutter docs open and their site asks the view to sign in to a realm named Ruddr too, '
      'then the app leaves the answer to the view, giving no token.',
      (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);
        answerProxyController();
        await showDesignPagesAt(
          tester,
          backend,
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );
        await openEach(tester, [flutterTesting]);

        final answer = await view.asksKey(
          tester,
          host: 'docs.flutter.dev',
          realm: 'Ruddr',
          asked: 1,
        );

        expect(answer, isNull);
      },
    );

    testWidgets(
      "when the server's machine asks the view to sign in to another site of its own, its dashboard, "
      'then the app leaves the answer to the view, giving no token.',
      (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);
        answerProxyController();
        await showDesignPagesAt(
          tester,
          backend,
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );
        await openEach(tester, ['http://pc.tailnet.ts.net:3000/']);

        final answer = await view.asksKey(
          tester,
          host: 'pc.tailnet.ts.net',
          realm: 'Dashboard',
          asked: 1,
        );

        expect(answer, isNull);
      },
    );
  });

  testWidgets(
    "Given Design pages on the phone, on Android's web view, its server at pc.tailnet.ts.net reading its proxy for localhost at 8743, "
    'when the server reads none, as after a restart without one, '
    'then every web view takes the proxy off, reaching its own localhost again.',
    (tester) async {
      AndroidWebViewCreation().answer(tester);
      final proxies = answerProxyController();
      final backend = artifactBackend()
        ..machine = const Machine(proxyPort: 8743);
      await showDesignPagesAt(
        tester,
        backend,
        server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
      );

      backend.machine = const Machine();
      await letPageSettle(tester);

      expect(
        [for (final call in proxies) call.method],
        ['setProxyOverride', 'clearProxyOverride'],
      );
    },
  );

  group("Given a site's view on Android's web view, as big as the phone's screen,", () {
    testWidgets(
      "when the sync demo at localhost:5173 loads before the app knows the server's proxy, "
      'then the view asks no load until the app is told the proxy and Android took it.',
      (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);
        final taken = Completer<void>();
        answerProxyController(takes: taken.future);
        final web = WebPageWeb(FakeBackend());
        addTearDown(web.dispose);
        late SiteSurface site;
        await showPageView(
          tester,
          size: phoneDrawing,
          zoom: 1,
          site: true,
          web: web,
          onSurface: (surface) => site = surface as SiteSurface,
        );

        unawaited(site.load(Uri.parse(syncDemo)));
        await tester.pump();
        final untold = [...view.loadsAsked];
        web.localhost((host: 'pc.tailnet.ts.net', port: 8743));
        await tester.pump();
        final untaken = [...view.loadsAsked];
        taken.complete();
        await tester.pump();

        expect(
          [untold, untaken, view.loadsAsked],
          [
            <String>[],
            <String>[],
            [syncDemo],
          ],
        );
      },
    );

    testWidgets(
      "when the sync demo loads before the app knows the server's proxy and the Flutter docs load after it, "
      'then the view loads the Flutter docs alone, the sync demo never taking their place.',
      (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);
        answerProxyController();
        final web = WebPageWeb(FakeBackend());
        addTearDown(web.dispose);
        late SiteSurface site;
        await showPageView(
          tester,
          size: phoneDrawing,
          zoom: 1,
          site: true,
          web: web,
          onSurface: (surface) => site = surface as SiteSurface,
        );

        unawaited(site.load(Uri.parse(syncDemo)));
        await tester.pump();
        unawaited(site.load(Uri.parse(flutterTesting)));
        await tester.pump();
        web.localhost((host: 'pc.tailnet.ts.net', port: 8743));
        await tester.pump();
        await tester.pump();

        expect(view.loadsAsked, [flutterTesting]);
      },
    );

    testWidgets(
      "when the sync demo loads before the app knows the server's proxy and the view goes back, "
      'then the view never loads the sync demo.',
      (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);
        answerProxyController();
        final web = WebPageWeb(FakeBackend());
        addTearDown(web.dispose);
        late SiteSurface site;
        await showPageView(
          tester,
          size: phoneDrawing,
          zoom: 1,
          site: true,
          web: web,
          onSurface: (surface) => site = surface as SiteSurface,
        );

        unawaited(site.load(Uri.parse(syncDemo)));
        await tester.pump();
        unawaited(site.back());
        await tester.pump();
        web.localhost((host: 'pc.tailnet.ts.net', port: 8743));
        await tester.pump();
        await tester.pump();

        expect(view.loadsAsked, isEmpty);
      },
    );

    testWidgets(
      "when the sync demo loads before the app knows the server's proxy and the view reloads, "
      'then the view loads the sync demo once the proxy is ready.',
      (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);
        answerProxyController();
        final web = WebPageWeb(FakeBackend());
        addTearDown(web.dispose);
        late SiteSurface site;
        await showPageView(
          tester,
          size: phoneDrawing,
          zoom: 1,
          site: true,
          web: web,
          onSurface: (surface) => site = surface as SiteSurface,
        );

        unawaited(site.load(Uri.parse(syncDemo)));
        await tester.pump();
        unawaited(site.reload());
        await tester.pump();
        web.localhost((host: 'pc.tailnet.ts.net', port: 8743));
        await tester.pump();
        await tester.pump();

        expect(view.loadsAsked, [syncDemo]);
      },
    );

    testWidgets(
      "when the Flutter docs load before the app knows the server's proxy, "
      'then the view loads them at once, as before.',
      (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);
        answerProxyController();
        late SiteSurface site;
        await showPageView(
          tester,
          size: phoneDrawing,
          zoom: 1,
          site: true,
          onSurface: (surface) => site = surface as SiteSurface,
        );

        unawaited(site.load(Uri.parse(flutterTesting)));
        await tester.pump();

        expect(view.loadsAsked, [flutterTesting]);
      },
    );
  });

  group(
    "Given the phone's web views going through the server's proxy at pc.tailnet.ts.net:8743,",
    () {
      late WebPageWeb web;
      late List<MethodCall> proxies;

      setUp(() {
        TestWidgetsFlutterBinding.ensureInitialized();
        AndroidInAppWebViewPlatform.registerWith();
        proxies = answerProxyController();
        web = WebPageWeb(PagesPage.backend())
          ..localhost((host: 'pc.tailnet.ts.net', port: 8743));
      });

      tearDown(() => web.dispose());

      test(
        "when an agent's page opens on the phone, "
        "then every web view keeps the page's own address off the proxy, on the phone's own 127.0.0.1.",
        () async {
          final url = await web.pageRoot(PagesPage.id).urlOf(1, PagesPage.file);

          expect(overrideOf(proxies.last)?.bypass, [
            '*',
            '<-loopback>',
            '127.0.0.1:${url.port}',
          ]);
        },
      );

      test(
        'when a second page opens beside a first, '
        "then every web view keeps both pages' addresses off the proxy (A740).",
        () async {
          final first = await web
              .pageRoot(PagesPage.id)
              .urlOf(1, PagesPage.file);

          final second = await web
              .pageRoot(PagesPage.id)
              .urlOf(1, PagesPage.file);

          expect(overrideOf(proxies.last)?.bypass, [
            '*',
            '<-loopback>',
            '127.0.0.1:${first.port}',
            '127.0.0.1:${second.port}',
          ]);
        },
      );

      test(
        'when the first of two pages closes, '
        "then the second's address alone stays off the proxy (A740).",
        () async {
          final first = web.pageRoot(PagesPage.id);
          await first.urlOf(1, PagesPage.file);
          final second = await web
              .pageRoot(PagesPage.id)
              .urlOf(1, PagesPage.file);

          await first.drop();

          expect(overrideOf(proxies.last)?.bypass, [
            '*',
            '<-loopback>',
            '127.0.0.1:${second.port}',
          ]);
        },
      );
    },
  );

  group(
    "Given Design pages on the phone, its PC not heard from yet, so that the phone can't tell how to reach its localhost,",
    () {
      late _Unheard backend;

      setUp(() => backend = _Unheard());

      Future<AndroidWebViewCreation> show(WidgetTester tester) async {
        final view = AndroidWebViewCreation()..answer(tester);
        answerProxyController();
        await showDesignPagesAt(
          tester,
          backend,
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );
        return view;
      }

      testWidgets(
        'when the sync demo at localhost:5173 opens, '
        'then its place says Opening localhost:5173, loading nothing (L696).',
        (tester) async {
          final view = await show(tester);

          await openEach(tester, [syncDemo]);

          expect(faceSays('Opening localhost:5173…'), findsOneWidget);
          expect(view.loadsAsked, isEmpty);
        },
      );

      testWidgets(
        'when the sync demo at localhost:5173 opens out of reach of the PC, '
        'then its place says Waiting for the server (L696).',
        (tester) async {
          await show(tester);
          backend.loseServer(after: const Duration(seconds: 3));
          await deliver(tester);

          await openEach(tester, [syncDemo]);

          expect(faceSays('Waiting for the server'), findsOneWidget);
        },
      );

      testWidgets(
        'when the sync demo at localhost:5173 opens and the PC answers, '
        'then it loads by itself, its place saying nothing more (L696).',
        (tester) async {
          final view = await show(tester);
          await openEach(tester, [syncDemo]);

          backend.answers(const Machine(proxyPort: 8743));
          await deliver(tester);
          await letPageSettle(tester);

          expect(view.loadsAsked, [syncDemo]);
          expect(find.byType(OnItsWayFace), findsNothing);
        },
      );

      testWidgets('when the Flutter docs open, '
          'then their view loads them at once (L696).', (tester) async {
        final view = await show(tester);

        await openEach(tester, [flutterTesting]);

        expect(view.loadsAsked, [flutterTesting]);
        expect(find.byType(OnItsWayFace), findsNothing);
      });
    },
  );
}

/// Design pages' backend whose PC tells nothing of itself until it
/// [answers].
class _Unheard extends FakeBackend {
  _Unheard() : super(chats: [PagesPage.chat]);

  final _readings = StreamController<Machine>.broadcast();

  @override
  Stream<Machine> watchMachine() => _readings.stream;

  void answers(Machine machine) => _readings.add(machine);
}
