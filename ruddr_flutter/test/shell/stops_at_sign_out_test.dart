import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/change.dart' show ServerChanges;
import 'package:ruddr_flutter/src/shell/startup.dart' show FootLineView;

import '../support/app.dart' show deliver, mouseIn;
import '../support/captures.dart';
import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show settle;
import '../support/server_setup.dart';
import '../support/system.dart';
import '../support/threads.dart' show iconNamed;
import '../support/wsl.dart';
import 'server_setup_flow_test.dart' show linuxCarrying;
import 'startup_test.dart' show loseServer, reachServer;

// A Linux that wouldn't keep the server running once you sign out, as install.sh
// found it (S953): the foot says so, with the command that keeps it, though the
// server went in well.

const keeps = 'sudo loginctl enable-linger mia';
const line = 'Ruddr stops when you sign out';

final foot = find.byType(FootLineView);

/// The Linux app opened with no server yet, whose [setup] puts it in, and the
/// server answering, its machine read with hc's core answering (mechanics only).
Future<ServerNotUpYet> openFirst(
  WidgetTester tester,
  FakeServerSetup setup,
) async {
  final backend = ServerNotUpYet();
  await showDesktop(
    tester,
    backend,
    overrides: linuxCarrying('b7', number: 7, setup: setup, found: false),
  );
  await reachServer(tester, backend);
  backend.readMachine(MachinePage.drawn.copyWith(coreAnswers: true));
  await deliver(tester);
  await settle(tester);
  return backend;
}

void main() {
  group(
    "Given the Linux app with no server yet, and an install.sh that puts it in and gives `sudo loginctl enable-linger mia`, as this Linux ends it once you sign out,",
    () {
      late FakeServerSetup setup;

      setUp(() {
        setup = FakeServerSetup()..stopsAtSignOut = keeps;
      });

      testWidgets(
        'when the window starts, and the server answers, '
        'then the foot says Ruddr stops when you sign out, with Copy (S953).',
        (tester) async {
          await openFirst(tester, setup);

          expect(footSays(tester), '$line · Copy');
        },
      );

      testWidgets(
        'when the window starts, the server answers, and the pointer rests on that line, '
        "then its tip says that its agents stop too, and the command that keeps them (S953).",
        (tester) async {
          await openFirst(tester, setup);

          await (await mouseIn(
            tester,
          )).moveTo(tester.getCenter(find.text(line)));
          await settle(tester);

          expect(
            tipSays(
              find.text(line),
              'Its agents stop too. Run this in a terminal to keep them:\n'
              'sudo loginctl enable-linger mia',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when the window starts, the server answers, and Copy is clicked, '
        'then the clipboard holds the command (S953).',
        (tester) async {
          String? copied;
          final messenger = tester.binding.defaultBinaryMessenger;
          messenger.setMockMethodCallHandler(SystemChannels.platform, (
            call,
          ) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String;
            }
            return null;
          });
          addTearDown(
            () => messenger.setMockMethodCallHandler(
              SystemChannels.platform,
              null,
            ),
          );
          await openFirst(tester, setup);

          await tester.tap(
            find.descendant(of: foot, matching: find.text('Copy')),
          );
          await tester.pump(const Duration(seconds: 2));

          expect(copied, 'sudo loginctl enable-linger mia');
        },
      );

      testWidgets(
        'when the window starts, the server answers, and × is clicked, '
        'then the foot says nothing (S953).',
        (tester) async {
          await openFirst(tester, setup);

          await tester.tap(
            find.descendant(of: foot, matching: iconNamed('Close')),
          );
          await settle(tester);

          expect(footSays(tester), isNull);
        },
      );

      testWidgets(
        'when the window starts, the server answers, and then is lost, '
        'then the foot says that it is out of reach, not that line (S953).',
        (tester) async {
          final backend = await openFirst(tester, setup);

          await loseServer(tester, backend);

          expect(footSays(tester), isNot(contains(line)));
        },
      );
    },
  );

  testWidgets(
    'Given the Linux app carrying the server b7, its number 7, its server running b5, its number 5, and an install.sh that updates it and gives `sudo loginctl enable-linger mia`, '
    'when the window starts, and the server runs b7, '
    'then the foot says Ruddr stops when you sign out, with Copy (S953).',
    (tester) async {
      final setup = FakeServerSetup(hasUnit: true)..stopsAtSignOut = keeps;
      final backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: true),
        serverRuns: const ServerChanges(
          build: 'b5',
          buildNumber: 5,
          changes: [],
        ),
      );
      await showDesktop(
        tester,
        backend,
        overrides: linuxCarrying('b7', number: 7, setup: setup),
      );

      backend.serverRuns = const ServerChanges(
        build: 'b7',
        buildNumber: 7,
        changes: [],
      );
      await loseServer(tester, backend);
      await reachServer(tester, backend);
      await settle(tester);

      expect(footSays(tester), '$line · Copy');
    },
  );

  testWidgets(
    'Given the foot saying that Ruddr stops when you sign out, in the light theme, '
    'when the window is captured, and again with the pointer on that line, '
    'then each capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openFirst(tester, FakeServerSetup()..stopsAtSignOut = keeps);

      final alone = await captureWindow(tester, 'foot-sign-out.light');
      await (await mouseIn(tester)).moveTo(tester.getCenter(find.text(line)));
      await settle(tester);
      final tipped = await captureWindow(tester, 'foot-sign-out-tip.light');

      expect([alone, tipped], [desktopDrawing, desktopDrawing]);
    },
  );

  testWidgets(
    'Given the foot saying that Ruddr stops when you sign out, in the dark theme, '
    'when the window is captured, and again with the pointer on that line, '
    'then each capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openFirst(tester, FakeServerSetup()..stopsAtSignOut = keeps);

      final alone = await captureWindow(tester, 'foot-sign-out.dark');
      await (await mouseIn(tester)).moveTo(tester.getCenter(find.text(line)));
      await settle(tester);
      final tipped = await captureWindow(tester, 'foot-sign-out-tip.dark');

      expect([alone, tipped], [desktopDrawing, desktopDrawing]);
    },
  );
}
