import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../shell/live_pages_test.dart' show openEach;
import '../shell/page_failure_test.dart' show triesAgain;
import '../shell/waits_for_test.dart' show faceSays;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing, phoneStack;
import '../support/phone_issues.dart' show goBack;
import '../support/webview.dart';
import 'live_page_test.dart' show flutterTesting, shownPage, syncDemo;
import 'localhost_links_test.dart' show showDesignPagesAt;

// On an iPhone, a desktop's localhost link opens the desktop's page through
// the server's proxy, as on Android (S552; S375, SPEC §14): every web view
// of the app sends localhost, and the names under it, there, the paired
// token its key, through the runner's own channel. iOS sends no address
// through a proxy, so a link to 127.0.0.1 or [::1] loads at localhost, at
// its port and path. Below iOS 17, which takes no proxy for a web view, a
// localhost link says why it can't open, never loading the phone's own.

void main() {
  group('Given Design pages on an iPhone from iOS 17 on, its server at pc.tailnet.ts.net reading its proxy for localhost at 8743, '
      'and paired with the token "paired-token",', () {
    late FakeBackend backend;

    setUp(() {
      backend = artifactBackend()
        ..machine = const Machine(proxyPort: 8743)
        ..pairedToken = 'paired-token';
    });

    testWidgets(
      'when the app starts, '
      "then every web view sends localhost to the proxy, at the server's own host, the paired token its key (S552).",
      (tester) async {
        IOSWebViewCreation().answer(tester);
        final proxies = answerIPhoneProxy(takes: true);

        await showDesignPagesAt(
          tester,
          backend,
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );

        expect(
          [
            for (final call in proxies) [call.method, call.arguments],
          ],
          [
            [
              'set',
              {
                'host': 'pc.tailnet.ts.net',
                'port': 8743,
                'token': 'paired-token',
              },
            ],
          ],
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'when the sync demo at localhost:5173 opens, '
      "then its view loads it at its own address, as Android's does (S552).",
      (tester) async {
        final view = IOSWebViewCreation()..answer(tester);
        answerIPhoneProxy(takes: true);
        await showDesignPagesAt(
          tester,
          backend,
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );

        await openEach(tester, [syncDemo]);

        expect(view.loadsAsked, [syncDemo]);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      "when a dev server's page at http://127.0.0.1:8000/admin/ opens, "
      'then its view loads it at localhost:8000, at the same path, which the proxy takes (S552).',
      (tester) async {
        final view = IOSWebViewCreation()..answer(tester);
        answerIPhoneProxy(takes: true);
        await showDesignPagesAt(
          tester,
          backend,
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );

        await openEach(tester, ['http://127.0.0.1:8000/admin/']);

        expect(view.loadsAsked, ['http://localhost:8000/admin/']);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      "when a dev server's page at http://[::1]:8000/admin/ opens, "
      'then its view loads it at localhost:8000, at the same path, which the proxy takes (S552).',
      (tester) async {
        final view = IOSWebViewCreation()..answer(tester);
        answerIPhoneProxy(takes: true);
        await showDesignPagesAt(
          tester,
          backend,
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );

        await openEach(tester, ['http://[::1]:8000/admin/']);

        expect(view.loadsAsked, ['http://localhost:8000/admin/']);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      "when a dev server's page at http://127.0.0.1:8000/admin/ opens, its view telling it's at localhost:8000, and you open the same link again, "
      'then the page it has there shows, never loaded again (S552).',
      (tester) async {
        final view = IOSWebViewCreation()..answer(tester);
        answerIPhoneProxy(takes: true);
        await showDesignPagesAt(
          tester,
          backend,
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );

        await openEach(tester, ['http://127.0.0.1:8000/admin/']);
        await view.goesTo(tester, Uri.parse('http://localhost:8000/admin/'));
        await letPageSettle(tester);
        await openEach(tester, ['http://127.0.0.1:8000/admin/']);

        expect(view.loadsAsked, ['http://localhost:8000/admin/']);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'when it pairs again with the same PC, as "token-paired-again", and the sync demo at localhost:5173 opens, '
      'then every web view gives the proxy the new token, the one it takes now (S552).',
      (tester) async {
        IOSWebViewCreation().answer(tester);
        final proxies = answerIPhoneProxy(takes: true);
        await showDesignPagesAt(
          tester,
          backend,
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );

        backend.pairedToken = 'token-paired-again';
        await openEach(tester, [syncDemo]);

        expect(
          [
            for (final call in proxies)
              (call.method, (call.arguments as Map)['token']),
          ],
          [('set', 'paired-token'), ('set', 'token-paired-again')],
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('when the Flutter docs open, '
        'then its view loads them at their own address, as before (S552).', (
      tester,
    ) async {
      final view = IOSWebViewCreation()..answer(tester);
      answerIPhoneProxy(takes: true);
      await showDesignPagesAt(
        tester,
        backend,
        server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
      );

      await openEach(tester, [flutterTesting]);

      expect(view.loadsAsked, [flutterTesting]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group(
    "Given the sync demo at localhost:5173 open on an iPhone from iOS 17 on, its web views going through its server's proxy,",
    () {
      Future<IOSWebViewCreation> openDemo(WidgetTester tester) async {
        final view = IOSWebViewCreation()..answer(tester);
        answerIPhoneProxy(takes: true);
        await showDesignPagesAt(
          tester,
          artifactBackend()..machine = const Machine(proxyPort: 8743),
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );
        await openEach(tester, [syncDemo]);
        return view;
      }

      testWidgets(
        'when a link in it leads to http://127.0.0.1:8000/admin/, '
        'then its view loads localhost:8000 instead, at the same path (L696).',
        (tester) async {
          final view = await openDemo(tester);

          final goesOn = await view.moves(
            tester,
            'http://127.0.0.1:8000/admin/',
          );

          expect(goesOn, isFalse);
          expect(view.loadsAsked, [syncDemo, 'http://localhost:8000/admin/']);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );

      testWidgets(
        'when a link in it leads to http://[::1]:8000/admin/, '
        'then its view loads localhost:8000 instead, at the same path (L696).',
        (tester) async {
          final view = await openDemo(tester);

          final goesOn = await view.moves(tester, 'http://[::1]:8000/admin/');

          expect(goesOn, isFalse);
          expect(view.loadsAsked, [syncDemo, 'http://localhost:8000/admin/']);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );

      testWidgets(
        'when a link in it leads to http://127.0.0.1:8000/admin/, and WebKit tells that move as one that failed, '
        'then its place says of no failure (L696).',
        (tester) async {
          final view = await openDemo(tester);

          await view.moves(tester, 'http://127.0.0.1:8000/admin/');
          await view.tells(
            tester,
            // WebKit's own code for a move its app stopped.
            unreachedCall(Uri.parse('http://127.0.0.1:8000/admin/'), 102),
          );
          await letPageSettle(tester);

          expect(faceSays("Couldn't open 127.0.0.1"), findsNothing);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );

      testWidgets('when a link in it leads to the Flutter docs, '
          'then it goes on by itself (L696).', (tester) async {
        final view = await openDemo(tester);

        final goesOn = await view.moves(tester, flutterTesting);

        expect(goesOn, isTrue);
        expect(view.loadsAsked, [syncDemo]);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

      testWidgets('when a frame in it loads http://127.0.0.1:8000/admin/, '
          "then the page stays where it is, the frame's load its own (L696).", (
        tester,
      ) async {
        final view = await openDemo(tester);

        final goesOn = await view.moves(
          tester,
          'http://127.0.0.1:8000/admin/',
          main: false,
        );

        expect(goesOn, isTrue);
        expect(view.loadsAsked, [syncDemo]);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

      testWidgets(
        'when it opens a popup to http://127.0.0.1:5173/sign-in, which loads there first, '
        'then a tab at localhost:5173 loads it at the same path (L696).',
        (tester) async {
          final view = await openDemo(tester);

          await view.asksWindow(
            tester,
            'http://127.0.0.1:5173/sign-in',
            window: 20,
          );
          await letPageSettle(tester);
          final goesOn = await view.moves(
            tester,
            'http://127.0.0.1:5173/sign-in',
          );

          expect(goesOn, isFalse);
          expect('${shownPage(tester)?.url}', 'http://localhost:5173/sign-in');
          expect(view.loadsAsked, [syncDemo, 'http://localhost:5173/sign-in']);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );

      testWidgets(
        "when it opens a popup to http://127.0.0.1:5173/sign-in, whose view asks of its first move and says its page's size before the app hears it, "
        'then the move is stopped, and the tab loads it at localhost:5173 (L696).',
        (tester) async {
          final view = await openDemo(tester);
          view.firstMoves[20] = 'http://127.0.0.1:5173/sign-in';

          await view.asksWindow(
            tester,
            'http://127.0.0.1:5173/sign-in',
            window: 20,
          );
          await letPageSettle(tester);

          expect(view.firstMovesGoOn[20], isFalse);
          expect(view.loadsAsked, [syncDemo, 'http://localhost:5173/sign-in']);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );
    },
  );

  group(
    "Given an agent's page open on an iPhone from Design pages' chat, its web views going through its server's proxy,",
    () {
      Future<IOSWebViewCreation> openPage(WidgetTester tester) async {
        final view = IOSWebViewCreation()..answer(tester);
        answerIPhoneProxy(takes: true);
        await showDesignPagesAt(
          tester,
          artifactBackend()..machine = const Machine(proxyPort: 8743),
          server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        );
        await openPageIn(tester);
        return view;
      }

      testWidgets(
        'when its link to http://127.0.0.1:8000/admin/ is tapped, '
        "then the site's own screen opens over the page's, its view loading localhost:8000 at the same path (A727).",
        (tester) async {
          final view = await openPage(tester);

          await view.clicksLink(tester, 'http://127.0.0.1:8000/admin/');
          await letPageSettle(tester);

          expect(
            {'screens': phoneStack(tester), 'loads': view.loadsAsked.last},
            {
              'screens': ['Home', 'ChatScreen', 'PageScreen', 'LivePageScreen'],
              'loads': 'http://localhost:8000/admin/',
            },
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );

      testWidgets(
        'when its link to http://127.0.0.1:8000/admin/ is tapped and you go back, '
        "then the page's screen is on top again (A727).",
        (tester) async {
          final view = await openPage(tester);

          await view.clicksLink(tester, 'http://127.0.0.1:8000/admin/');
          await letPageSettle(tester);
          await goBack(tester);
          await letPageSettle(tester);

          expect(phoneStack(tester), ['Home', 'ChatScreen', 'PageScreen']);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );
    },
  );

  testWidgets(
    "Given a page's view on an iPhone whose PC hasn't said how to reach its localhost, "
    "when the page goes to its own address, on the phone's own 127.0.0.1, "
    'then it goes on, waiting for no word of the PC (L696).',
    (tester) async {
      final view = IOSWebViewCreation()..answer(tester);
      answerIPhoneProxy(takes: true);
      final web = WebPageWeb(PagesPage.backend());
      addTearDown(web.dispose);
      final own = (await tester.runAsync(
        () => web.pageRoot(PagesPage.id).urlOf(1, PagesPage.file),
      ))!;
      late final PageSurface surface;
      await showPageView(
        tester,
        size: phoneDrawing,
        zoom: 1,
        web: web,
        onSurface: (made) => surface = made as PageSurface,
      );
      unawaited(surface.load(own).catchError((Object _) {}));
      await tester.pump();

      final goesOn = await view.moves(tester, '$own');

      expect(goesOn, isTrue);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    "Given an iPhone's web views going through the server's proxy at pc.tailnet.ts.net:8743, and an agent's page the app serves on the phone's own 127.0.0.1, a second page beside it, "
    'when a view of a web page opens it at its address there, '
    "then the view loads it at that address, the phone's own, never at the PC's localhost (S552; A740).",
    (tester) async {
      final view = IOSWebViewCreation()..answer(tester);
      answerIPhoneProxy(takes: true);
      final web = WebPageWeb(PagesPage.backend())
        ..localhost((host: 'pc.tailnet.ts.net', port: 8743));
      addTearDown(web.dispose);
      final own = (await tester.runAsync(
        () => web.pageRoot(PagesPage.id).urlOf(1, PagesPage.file),
      ))!;
      await tester.runAsync(
        () => web.pageRoot(PagesPage.id).urlOf(1, PagesPage.file),
      );
      late SiteSurface site;
      await showPageView(
        tester,
        size: phoneDrawing,
        zoom: 1,
        site: true,
        web: web,
        onSurface: (surface) => site = surface as SiteSurface,
      );

      unawaited(site.load(own));
      await tester.pump();
      await tester.pump();

      expect(view.loadsAsked, ['$own']);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    "Given an iPhone's web views going through the server's proxy at pc.tailnet.ts.net:8743, and a web page's view, "
    'when you send the view to http://127.0.0.1:8000/admin/, '
    'then it loads localhost:8000, at the same path, which the proxy takes (S552).',
    (tester) async {
      final view = IOSWebViewCreation()..answer(tester);
      answerIPhoneProxy(takes: true);
      final web = WebPageWeb(FakeBackend())
        ..localhost((host: 'pc.tailnet.ts.net', port: 8743));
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

      unawaited(site.load(Uri.parse('http://127.0.0.1:8000/admin/')));
      await tester.pump();
      await tester.pump();

      expect(view.loadsAsked, ['http://localhost:8000/admin/']);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'Given Design pages on an iPhone from iOS 17 on, its web views going through the proxy its server at pc.tailnet.ts.net reads for localhost, '
    'when it pairs again, its runner failing as it takes the new token, and the sync demo at localhost:5173 opens, '
    "then its view loads nothing, never the phone's own localhost (S552).",
    (tester) async {
      final view = IOSWebViewCreation()..answer(tester);
      answerIPhoneProxy(takes: true);
      final backend = artifactBackend()
        ..machine = const Machine(proxyPort: 8743)
        ..pairedToken = 'paired-token';
      await showDesignPagesAt(
        tester,
        backend,
        server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
      );

      failIPhoneProxy();
      backend.pairedToken = 'token-paired-again';
      await openEach(tester, [syncDemo]);

      expect(view.loadsAsked, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'Given Design pages on an iPhone from iOS 17 on, its server at pc.tailnet.ts.net reading its proxy for localhost at 8743, '
    'when the server reads none, as after a restart without one, '
    'then every web view takes the proxy off, reaching its own localhost again (S552).',
    (tester) async {
      IOSWebViewCreation().answer(tester);
      final proxies = answerIPhoneProxy(takes: true);
      final backend = artifactBackend()
        ..machine = const Machine(proxyPort: 8743);
      await showDesignPagesAt(
        tester,
        backend,
        server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
      );

      backend.machine = const Machine();
      await letPageSettle(tester);

      expect([for (final call in proxies) call.method], ['set', 'clear']);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  group(
    'Given Design pages on an iPhone below iOS 17, which takes no proxy for its web views, its server at pc.tailnet.ts.net reading its proxy for localhost at 8743,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = artifactBackend()..machine = const Machine(proxyPort: 8743);
      });

      testWidgets(
        'when the sync demo at localhost:5173 opens, '
        "then its view loads nothing, never the phone's own localhost (S552).",
        (tester) async {
          final view = IOSWebViewCreation()..answer(tester);
          answerIPhoneProxy(takes: false);
          await showDesignPagesAt(
            tester,
            backend,
            server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
          );

          await openEach(tester, [syncDemo]);

          expect(view.loadsAsked, isEmpty);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );

      testWidgets(
        'when the sync demo at localhost:5173 opens, '
        "then its place says it couldn't open localhost, as this iPhone needs iOS 17 or later to open localhost links, with nothing to try again (S552).",
        (tester) async {
          IOSWebViewCreation().answer(tester);
          answerIPhoneProxy(takes: false);
          await showDesignPagesAt(
            tester,
            backend,
            server: Uri.parse('http://pc.tailnet.ts.net:8740/'),
          );

          await openEach(tester, [syncDemo]);

          expect(
            (
              says: faceSays("Couldn't open localhost").evaluate().length,
              why: faceSays(
                "this iPhone needs iOS 17 or later to open localhost links",
              ).evaluate().length,
              button: triesAgain.evaluate().length,
            ),
            (says: 1, why: 1, button: 0),
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );
    },
  );
}
