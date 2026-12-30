import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/startup.dart' show FootLineView;

import '../support/app.dart' show deliver, mouseIn;
import '../support/captures.dart';
import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show settle;
import '../support/system.dart';
import '../support/wsl.dart' show footSays;

// A Linux that's nearly out of file watchers (S972): the foot says so, with the
// command that gives your account more, and it goes once there's room.

const line = 'Your Linux is nearly out of file watchers: 118 of 128';
const more =
    'echo fs.inotify.max_user_instances=1024 | sudo tee /etc/sysctl.d/99-z-ruddr.conf '
    '&& sudo sysctl -p /etc/sysctl.d/99-z-ruddr.conf';

final foot = find.byType(FootLineView);

/// The window on a machine whose account's file watchers are [watchers], or that has
/// room for null (mechanics only).
Future<FakeBackend> openWith(
  WidgetTester tester,
  AccountWatchers? watchers,
) async {
  final backend = FakeBackend(
    machine: MachinePage.drawn.copyWith(
      coreAnswers: true,
      fileWatchers: watchers,
    ),
  );
  await showDesktop(tester, backend);
  await settle(tester);
  return backend;
}

void main() {
  testWidgets('Given a Linux whose account holds 118 of its 128 file watchers, '
      'when the window opens, '
      'then the foot says so, with Copy (S972).', (tester) async {
    await openWith(tester, const AccountWatchers(held: 118, most: 128));

    expect(footSays(tester), '$line · Copy');
  });

  testWidgets(
    'Given the foot saying that your Linux has 118 of its 128 file watchers taken, '
    'when the pointer rests on that line, '
    'then its tip says why it matters, and the command that gives your account 1,024 (S972).',
    (tester) async {
      await openWith(tester, const AccountWatchers(held: 118, most: 128));

      await (await mouseIn(tester)).moveTo(tester.getCenter(find.text(line)));
      await settle(tester);

      expect(
        tipSays(
          find.text(line),
          'With none left, your agents and their checks fail as they start. '
          'Run this in a terminal to give them more:\n$more',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given the foot saying that your Linux has 118 of its 128 file watchers taken, '
    'when Copy is clicked, '
    'then the clipboard holds the command that gives your account 1,024 (S972).',
    (tester) async {
      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await openWith(tester, const AccountWatchers(held: 118, most: 128));

      await tester.tap(find.descendant(of: foot, matching: find.text('Copy')));
      await tester.pump(const Duration(seconds: 2));

      expect(copied, more);
    },
  );

  testWidgets(
    'Given the foot saying that your Linux is nearly out of file watchers, '
    'when the server tells that there is room again, '
    'then the foot says nothing (S972).',
    (tester) async {
      final backend = await openWith(
        tester,
        const AccountWatchers(held: 118, most: 128),
      );

      final before = footSays(tester);

      backend.machine = backend.machine.copyWith(fileWatchers: null);
      await deliver(tester);
      await settle(tester);

      expect([before, footSays(tester)], ['$line · Copy', null]);
    },
  );

  testWidgets(
    'Given a Linux whose account may have 4,096 file watchers and holds 3,900, '
    'when the pointer rests on the foot\'s line, '
    'then the command gives it twice as many (S972).',
    (tester) async {
      await openWith(tester, const AccountWatchers(held: 3900, most: 4096));
      final line = find.text(
        'Your Linux is nearly out of file watchers: 3900 of 4096',
      );

      await (await mouseIn(tester)).moveTo(tester.getCenter(line));
      await settle(tester);

      expect(
        find.textContaining('max_user_instances=8192', findRichText: true),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given the foot saying that your Linux is nearly out of file watchers, in the light theme, '
    'when the window is captured, and again with the pointer on that line, '
    'then each capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openWith(tester, const AccountWatchers(held: 118, most: 128));

      final alone = await captureWindow(tester, 'foot-file-watchers.light');
      await (await mouseIn(tester)).moveTo(tester.getCenter(find.text(line)));
      await settle(tester);
      final tipped = await captureWindow(
        tester,
        'foot-file-watchers-tip.light',
      );

      expect([alone, tipped], [desktopDrawing, desktopDrawing]);
    },
  );

  testWidgets(
    'Given the foot saying that your Linux is nearly out of file watchers, in the dark theme, '
    'when the window is captured, and again with the pointer on that line, '
    'then each capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openWith(tester, const AccountWatchers(held: 118, most: 128));

      final alone = await captureWindow(tester, 'foot-file-watchers.dark');
      await (await mouseIn(tester)).moveTo(tester.getCenter(find.text(line)));
      await settle(tester);
      final tipped = await captureWindow(tester, 'foot-file-watchers-tip.dark');

      expect([alone, tipped], [desktopDrawing, desktopDrawing]);
    },
  );
}
