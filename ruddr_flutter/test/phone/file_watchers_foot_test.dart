import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show settle;
import '../support/system.dart';

// A Linux that's nearly out of file watchers (S972), on the phone: Home's foot
// says it over the machine's figures, in the desktop foot's words.

const line = 'Your Linux is nearly out of file watchers: 118 of 128';

/// How many lines on Home's foot read [words], in sight.
int footSaysInSight(String words) =>
    onFoot(find.text(words)).hitTestable().evaluate().length;

/// Home on the phone, on a machine whose account holds 118 of its 128 file
/// watchers (mechanics only).
Future<FakeBackend> showShort(WidgetTester tester) async {
  final backend = FakeBackend(
    chats: ChatState.atRest,
    machine: MachinePage.drawn.copyWith(
      fileWatchers: const AccountWatchers(held: 118, most: 128),
    ),
  );
  await showPhone(tester, backend);
  await settle(tester);
  return backend;
}

void main() {
  testWidgets('Given a PC whose account holds 118 of its 128 file watchers, '
      'when Home opens on the phone, '
      'then its foot says so, and why it matters (S972).', (tester) async {
    await showShort(tester);

    expect(
      [
        footSaysInSight(line),
        footSaysInSight(
          'With none left, your agents and their checks fail as they start. '
          'Run the command on your computer for more.',
        ),
      ],
      [1, 1],
    );
  });

  testWidgets(
    'Given Home\'s foot saying that your Linux has 118 of its 128 file watchers taken, '
    'when that line is tapped, '
    'then its tip shows the command that gives your account 1,024 (S972).',
    (tester) async {
      await showShort(tester);

      await tester.tap(onFoot(find.text(line)));
      await settle(tester);

      expect(
        tipSays(
          onFoot(find.text(line)),
          'Run this in a terminal on your computer to give them more:\n'
          'echo fs.inotify.max_user_instances=1024 | sudo tee /etc/sysctl.d/99-z-ruddr.conf '
          '&& sudo sysctl -p /etc/sysctl.d/99-z-ruddr.conf',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Home\'s foot saying that your Linux is nearly out of file watchers, '
    'when Copy is tapped, '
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
      await showShort(tester);

      await tester.tap(onFoot(find.text('Copy')));
      await tester.pump(const Duration(seconds: 2));

      expect(
        copied,
        'echo fs.inotify.max_user_instances=1024 | sudo tee /etc/sysctl.d/99-z-ruddr.conf '
        '&& sudo sysctl -p /etc/sysctl.d/99-z-ruddr.conf',
      );
    },
  );

  testWidgets(
    'Given Home\'s foot saying that your Linux is nearly out of file watchers, '
    'when the server tells that there is room again, '
    'then the foot has the figures alone (S972).',
    (tester) async {
      final backend = await showShort(tester);
      final before = footSaysInSight(line);

      backend.machine = backend.machine.copyWith(fileWatchers: null);
      await deliver(tester);
      await settle(tester);

      expect([before, footSaysInSight(line)], [1, 0]);
    },
  );

  testWidgets(
    'Given Home\'s foot saying that your Linux is nearly out of file watchers, '
    'when Home turns to Projects, '
    'then its foot says it there too (S972).',
    (tester) async {
      await showShort(tester);

      await tester.tap(find.text('Projects'));
      await settle(tester);

      expect(footSaysInSight(line), 1);
    },
  );

  testWidgets(
    'Given Home\'s foot saying that your Linux is nearly out of file watchers, in the light theme, '
    'when the phone is captured, and again with that line tapped, '
    'then each capture shows the line over the figures.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showShort(tester);

      await captureWindow(tester, 'phone-foot-file-watchers.light');
      await tester.tap(onFoot(find.text(line)));
      await settle(tester);
      await captureWindow(tester, 'phone-foot-file-watchers-tip.light');

      expect(footSaysInSight(line), 1);
    },
  );

  testWidgets(
    'Given Home\'s foot saying that your Linux is nearly out of file watchers, in the dark theme, '
    'when the phone is captured, and again with that line tapped, '
    'then each capture shows the line over the figures.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showShort(tester);

      await captureWindow(tester, 'phone-foot-file-watchers.dark');
      await tester.tap(onFoot(find.text(line)));
      await settle(tester);
      await captureWindow(tester, 'phone-foot-file-watchers-tip.dark');

      expect(footSaysInSight(line), 1);
    },
  );
}
