import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/server_service.dart';

import '../support/mac_install.dart' show KeptApps;
import 'server_setup_test.dart' show scratch, write;

// The service managers that run the server, asked to start one that ended
// (A539): systemd through the shell the app runs, here with a stand-in
// systemctl, and a Mac's launchd, with a stand-in launchctl.

/// A Linux PC in [folder], whose systemd says the server's unit is [state],
/// in the folder `ruddr`, and starts it unless it [refuses].
Future<LinuxServerService> systemdIn(
  String folder, {
  required String state,
  bool refuses = false,
}) async {
  await Directory('$folder/ruddr').create();
  await write('$folder/bin/systemctl', '''
#!/bin/sh
echo "\$*" >> "$folder/asked"
case \$2 in
  show) echo "$folder/ruddr" ;;
  is-active) echo $state; [ $state = active ] ;;
  start) exit ${refuses ? 5 : 0} ;;
esac
''', runnable: true);
  return LinuxServerService(
    environment: {'PATH': '$folder/bin:${Platform.environment['PATH']}'},
  );
}

/// How many times what [folder]'s stand-in was asked begins with [words].
Future<int> asked(String folder, String words) async => [
  for (final line in await File('$folder/asked').readAsLines())
    if (line.startsWith(words)) line,
].length;

/// A Mac in [folder], whose launchd prints [job] of the server's, none when
/// it has none, and whose [apps] answer for its login item.
Future<MacServerService> launchdIn(
  String folder, {
  required KeptApps apps,
  required String? job,
}) async {
  await write('$folder/job', job ?? '');
  await write('$folder/launchctl', '''
#!/bin/sh
echo "\$*" >> "$folder/asked"
case \$1 in
  print) cat "$folder/job"; exit ${job == null ? 113 : 0} ;;
esac
''', runnable: true);
  await write('$folder/asked', '');
  return MacServerService(apps: apps, launchctl: '$folder/launchctl');
}

void main() {
  late String folder;

  setUp(() async => folder = await scratch());

  test("Given a Linux PC whose server ended well, its unit inactive, "
      'when the app has it started, '
      'then systemd starts the unit once.', () async {
    final service = await systemdIn(folder, state: 'inactive');

    final stands = await service.startEnded();

    expect(stands, ServerStands.starts);
    expect(await asked(folder, '--user start'), 1);
  });

  test(
    "Given a Linux PC whose server failed too often for systemd to start it again, "
    'when the app has it started, '
    'then systemd forgets the failures before it starts the unit.',
    () async {
      final service = await systemdIn(folder, state: 'failed');

      final stands = await service.startEnded();

      final lines = await File('$folder/asked').readAsLines();
      expect(stands, ServerStands.starts);
      expect(lines.skip(lines.length - 2), [
        '--user reset-failed ruddr-server.service',
        '--user start --no-block ruddr-server.service',
      ]);
    },
  );

  test('Given a Linux PC whose server runs, '
      'when the app has it started, '
      'then it is left as it runs.', () async {
    final service = await systemdIn(folder, state: 'active');

    final stands = await service.startEnded();

    expect(stands, ServerStands.runs);
    expect(await asked(folder, '--user start'), 0);
  });

  test('Given a Linux PC whose systemd starts the server again by itself, '
      'when the app has it started, '
      'then it is left to systemd.', () async {
    final service = await systemdIn(folder, state: 'activating');

    final stands = await service.startEnded();

    expect(stands, ServerStands.runs);
    expect(await asked(folder, '--user start'), 0);
  });

  test('Given a Linux PC whose server is stopping, '
      'when the app has it started, '
      'then its stop goes on, with no start to call it off.', () async {
    final service = await systemdIn(folder, state: 'deactivating');

    final stands = await service.startEnded();

    expect(stands, ServerStands.runs);
    expect(await asked(folder, '--user start'), 0);
  });

  test(
    "Given a Linux PC whose server is stopped for an install.sh that staged the next in build.new a moment ago, "
    'when the app has it started, '
    'then it is left to the install.',
    () async {
      final service = await systemdIn(folder, state: 'inactive');
      await Directory('$folder/ruddr/build.new').create();

      final stands = await service.startEnded();

      expect(stands, ServerStands.runs);
      expect(await asked(folder, '--user start'), 0);
    },
  );

  test(
    "Given a Linux PC whose stopped server's old parts an install.sh set aside in build.old, "
    'when the app has it started, '
    'then nothing starts a set that may be half new.',
    () async {
      final service = await systemdIn(folder, state: 'inactive');
      await Directory('$folder/ruddr/build.old').create();

      final stands = await service.startEnded();

      expect(stands, ServerStands.runs);
      expect(await asked(folder, '--user start'), 0);
    },
  );

  test(
    "Given a Linux PC whose server stands stopped since an install.sh cut short 11 minutes ago, before its swap, "
    'when the app has it started, '
    'then systemd starts the unit once.',
    () async {
      final service = await systemdIn(folder, state: 'inactive');
      await Directory('$folder/ruddr/build.new').create();
      await Process.run('touch', [
        '-d',
        '11 minutes ago',
        '$folder/ruddr/build.new',
      ]);

      final stands = await service.startEnded();

      expect(stands, ServerStands.starts);
      expect(await asked(folder, '--user start'), 1);
    },
  );

  test("Given a Linux PC whose systemd can't start the server's unit, "
      'when the app has it started, '
      'then nothing is said to start.', () async {
    final service = await systemdIn(folder, state: 'inactive', refuses: true);

    final stands = await service.startEnded();

    expect(stands, ServerStands.unknown);
  });

  test("Given a Mac whose server ended well, its job still launchd's, "
      'when the app has it started, '
      'then launchd starts the job once.', () async {
    final service = await launchdIn(
      folder,
      apps: KeptApps()..item = 'on',
      job: '\tstate = not running\n\truns = 1\n\tlast exit code = 0\n',
    );

    final stands = await service.startEnded();

    expect(stands, ServerStands.starts);
    expect(await asked(folder, 'kickstart gui/'), 1);
  });

  test(
    "Given a Mac whose server ended, a byte that's no UTF-8 in the environment launchd tells of its job, "
    'when the app has it started, '
    'then launchd starts the job once.',
    () async {
      final service = await launchdIn(
        folder,
        apps: KeptApps()..item = 'on',
        job: '\tstate = not running\n',
      );
      await File(
        '$folder/job',
      ).writeAsBytes([0xFF, 0x0A], mode: FileMode.append);

      final stands = await service.startEnded();

      expect(stands, ServerStands.starts);
      expect(await asked(folder, 'kickstart gui/'), 1);
    },
  );

  test('Given a Mac whose server runs, '
      'when the app has it started, '
      'then it is left as it runs.', () async {
    final service = await launchdIn(
      folder,
      apps: KeptApps()..item = 'on',
      job: '\tstate = running\n\tpid = 35770\n',
    );

    final stands = await service.startEnded();

    expect(stands, ServerStands.runs);
    expect(await asked(folder, 'kickstart'), 0);
  });

  test(
    'Given a Mac whose launchd starts the server again by itself in a moment, '
    'when the app has it started, '
    'then it is left to launchd.',
    () async {
      final service = await launchdIn(
        folder,
        apps: KeptApps()..item = 'on',
        job: '\tstate = spawn scheduled\n\tlast exit code = 1\n',
      );

      final stands = await service.startEnded();

      expect(stands, ServerStands.runs);
      expect(await asked(folder, 'kickstart'), 0);
    },
  );

  test(
    "Given a Mac whose server's login item is on and whose launchd has no job of it, "
    'when the app has it started, '
    'then the item is registered anew.',
    () async {
      final apps = KeptApps()..item = 'on';
      final service = await launchdIn(folder, apps: apps, job: null);

      final stands = await service.startEnded();

      expect(stands, ServerStands.starts);
      expect(apps.asked, ['register', 'register anew']);
    },
  );

  test('Given a Mac whose server you switched off in Login Items, '
      'when the app has it started, '
      'then it stays off.', () async {
    final apps = KeptApps()..item = 'switchedOff';
    final service = await launchdIn(folder, apps: apps, job: null);

    final stands = await service.startEnded();

    expect(stands, ServerStands.switchedOff);
    expect(await asked(folder, 'kickstart'), 0);
    expect(apps.asked, ['register']);
  });
}
