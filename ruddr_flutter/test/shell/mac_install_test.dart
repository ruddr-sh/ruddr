import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/mac_install.dart';

import '../support/mac_install.dart';

// Ruddr goes into Applications on a Mac (A408; platform.md, *How people get
// it*; first-release/c1): opened from anywhere else, it registers no server
// and offers to install itself; Install puts a whole copy in this Mac's
// Applications, or in the one of your own, and opens it there.

void main() {
  group('Given build 8 of Ruddr, on the Mac of ana,', () {
    late KeptApps apps;

    setUp(() => apps = KeptApps());

    test('when it starts from the hidden copy macOS runs a download from, '
        'then it offers to install itself, and registers no server.', () {
      final offer = MacInstall.starting(
        executable:
            '/private/var/folders/x1/T/AppTranslocation/7C2E/d/Ruddr.app/Contents/MacOS/Ruddr',
        build: 'b8',
        number: 8,
        home: '/Users/ana',
        apps: apps,
      );

      expect(
        [offer?.app, offer?.folders, apps.asked],
        [
          '/private/var/folders/x1/T/AppTranslocation/7C2E/d/Ruddr.app',
          ['/Applications', '/Users/ana/Applications'],
          isEmpty,
        ],
      );
    });

    test('when it starts from the disk image it came in, '
        'then it offers to install itself, and registers no server.', () {
      final offer = MacInstall.starting(
        executable: '/Volumes/Ruddr/Ruddr.app/Contents/MacOS/Ruddr',
        build: 'b8',
        number: 8,
        home: '/Users/ana',
        apps: apps,
      );

      expect([offer?.app, apps.asked], ['/Volumes/Ruddr/Ruddr.app', isEmpty]);
    });

    test("when it starts from this Mac's Applications, "
        'then it offers nothing, and registers its server.', () {
      final offer = MacInstall.starting(
        executable: '/Applications/Ruddr.app/Contents/MacOS/Ruddr',
        build: 'b8',
        number: 8,
        home: '/Users/ana',
        apps: apps,
      );

      expect(
        [offer, apps.asked],
        [
          null,
          ['register'],
        ],
      );
    });

    test('when it starts from the Applications in their own folder, '
        'then it offers nothing, and registers its server.', () {
      final offer = MacInstall.starting(
        executable: '/Users/ana/Applications/Ruddr.app/Contents/MacOS/Ruddr',
        build: 'b8',
        number: 8,
        home: '/Users/ana',
        apps: apps,
      );

      expect(
        [offer, apps.asked],
        [
          null,
          ['register'],
        ],
      );
    });
  });

  test('Given a build of your own, which names no build, '
      'when it starts from the folder it was built in, '
      'then it offers nothing, and registers its server.', () {
    final apps = KeptApps();

    final offer = MacInstall.starting(
      executable:
          '/Users/ana/ruddr/build/macos/Build/Products/Release/Ruddr.app/Contents/MacOS/Ruddr',
      build: '',
      number: null,
      home: '/Users/ana',
      apps: apps,
    );

    expect(
      [offer, apps.asked],
      [
        null,
        ['register'],
      ],
    );
  });

  group('Given build 8 of Ruddr downloaded as Ruddr 2.app,', () {
    late ScratchMac mac;
    late MacInstall install;

    setUp(() async {
      mac = await ScratchMac.make();
      final app = await mac.ruddr(
        '${mac.root}/home/Downloads/Ruddr 2.app',
        number: 8,
        downloaded: true,
      );
      install = mac.installOf(app, number: 8);
    });

    test('when it installs itself on a Mac with no Ruddr, '
        "then it's in this Mac's Applications as Ruddr.app, whole and alone, "
        'and opens from there as the one you opened ends.', () async {
      await install.install();

      expect(
        [mac.holds(mac.applications), mac.apps.asked],
        [
          {'Ruddr.app': 'build 8'},
          ['open ${mac.applications}/Ruddr.app', 'end'],
        ],
      );
    });

    test('when it installs itself on a Mac with no Ruddr, '
        "then the one installed has lost the download's mark, "
        'and the download keeps its own.', () async {
      await install.install();

      expect(
        [mac.marked('${mac.applications}/Ruddr.app'), mac.marked(install.app)],
        [false, true],
      );
    });

    test("when someone who can't change this Mac's Applications installs it, "
        "then it's in the one of their own, made for it, "
        'and opens from there as the one they opened ends.', () async {
      await Process.run('chmod', ['a-w', mac.applications]);

      await install.install();

      expect(
        [
          mac.holds(mac.applications),
          mac.holds(mac.ownApplications),
          mac.apps.asked,
        ],
        [
          isEmpty,
          {'Ruddr.app': 'build 8'},
          ['open ${mac.ownApplications}/Ruddr.app', 'end'],
        ],
      );
    });

    test('when it installs itself where build 7 is, '
        'then build 7 quits and is replaced, build 8 opens there, '
        'and the one you opened ends.', () async {
      final there = '${mac.applications}/Ruddr.app';
      await mac.ruddr(there, number: 7);

      await install.install();

      expect(
        [mac.holds(mac.applications), mac.apps.asked],
        [
          {'Ruddr.app': 'build 8'},
          ['quit $there', 'open $there', 'end'],
        ],
      );
    });

    test("when it installs itself where build 7 is open and won't quit, "
        'then it says to quit it first, '
        'and build 7 stays, whole, nothing opened.', () async {
      final there = '${mac.applications}/Ruddr.app';
      await mac.ruddr(there, number: 7);
      mac.apps.staysOpen = true;

      final refused = await refusalOf(install);

      expect(
        [refused, mac.holds(mac.applications), mac.apps.asked],
        [
          "Quit the Ruddr that's open, then try again.",
          {'Ruddr.app': 'build 7'},
          ['quit $there'],
        ],
      );
    });

    test('when it installs itself where build 9 is, '
        'then build 9 stays, and opens as the one you opened ends.', () async {
      final there = '${mac.applications}/Ruddr.app';
      await mac.ruddr(there, number: 9);

      await install.install();

      expect(
        [mac.holds(mac.applications), mac.apps.asked],
        [
          {'Ruddr.app': 'build 9'},
          ['open $there', 'end'],
        ],
      );
    });

    test(
      'when it installs itself with build 9 in the Applications of your own, '
      "then build 9 opens as the one you opened ends, and nothing goes into this Mac's.",
      () async {
        final there = '${mac.ownApplications}/Ruddr.app';
        await mac.ruddr(there, number: 9);

        await install.install();

        expect(
          [mac.holds(mac.applications), mac.apps.asked],
          [
            isEmpty,
            ['open $there', 'end'],
          ],
        );
      },
    );

    test('when it installs itself where build 8 is, as a download too, '
        "then that one opens, its download's mark off, "
        'and the one you opened ends.', () async {
      final there = '${mac.applications}/Ruddr.app';
      await mac.ruddr(there, number: 8, downloaded: true);

      await install.install();

      expect(
        [mac.marked(there), mac.apps.asked],
        [
          false,
          ['open $there', 'end'],
        ],
      );
    });

    test(
      "when it installs itself where another company's app is named Ruddr, "
      "then that one stays, and Ruddr goes into your own folder's.",
      () async {
        await mac.ruddr(
          '${mac.applications}/Ruddr.app',
          number: 3,
          identifier: 'com.example.ruddr',
        );

        await install.install();

        expect(
          [mac.holds(mac.applications), mac.holds(mac.ownApplications)],
          [
            {'Ruddr.app': 'build 3'},
            {'Ruddr.app': 'build 8'},
          ],
        );
      },
    );

    test("when it installs itself where build 7 is, "
        "and its copy's signature doesn't hold, "
        "then it says why, "
        'and build 7 stays, whole, never asked to quit.', () async {
      await mac.ruddr('${mac.applications}/Ruddr.app', number: 7);
      await mac.stand(
        'codesign',
        r'echo "$4: a sealed resource is missing or invalid" >&2; exit 1',
      );

      final refused = await refusalOf(install);

      expect(
        [refused, mac.holds(mac.applications), mac.apps.asked],
        [
          'The copy was incomplete. Download Ruddr again.',
          {'Ruddr.app': 'build 7'},
          isEmpty,
        ],
      );
    });

    test('when it installs itself where build 7 is, '
        "and Apple's ticket is left out of its copy, "
        'then it says so, and build 7 stays, whole.', () async {
      await mac.ruddr('${mac.applications}/Ruddr.app', number: 7);
      await mac.stand(
        'ditto',
        r'cp -Rp "$1" "$2" && rm "$2/Contents/CodeResources"',
      );

      final refused = await refusalOf(install);

      expect(
        [refused, mac.holds(mac.applications)],
        [
          'The copy was incomplete. Download Ruddr again.',
          {'Ruddr.app': 'build 7'},
        ],
      );
    });

    test('when it installs itself where build 7 is, and the disk fills up, '
        "then it says the disk has no room, "
        'and build 7 stays, whole and alone.', () async {
      await mac.ruddr('${mac.applications}/Ruddr.app', number: 7);
      await mac.stand(
        'ditto',
        r'mkdir -p "$2" && echo "ditto: $2/Contents/MacOS/Ruddr: No space left on device" >&2; exit 1',
      );

      final refused = await refusalOf(install);

      expect(
        [refused, mac.holds(mac.applications)],
        [
          "There's no room left on the disk.",
          {'Ruddr.app': 'build 7'},
        ],
      );
    });
  });

  test("Given a signed app with a ticket and a download's mark, on a Mac, "
      "when it installs itself with macOS's own tools, "
      'then the one installed has its signature and its ticket whole, '
      'and no mark.', () async {
    final mac = await ScratchMac.make();
    final app = '${mac.root}/home/Downloads/Ruddr.app';
    await Directory('$app/Contents/MacOS').create(recursive: true);
    await File('$app/Contents/Info.plist').writeAsString(
      '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict>'
      '<key>CFBundleIdentifier</key><string>sh.ruddr.app</string>'
      '<key>CFBundleExecutable</key><string>Ruddr</string>'
      '<key>CFBundleVersion</key><string>8</string></dict></plist>',
    );
    await File('/usr/bin/true').copy('$app/Contents/MacOS/Ruddr');
    await Process.run('codesign', ['--force', '--sign', '-', app]);
    await File('$app/Contents/CodeResources').writeAsString('the ticket');
    await Process.run('xattr', [
      ...['-w', 'com.apple.quarantine', '0083;00000000;Safari;', app],
    ]);

    await MacInstall(
      app: app,
      number: 8,
      folders: [mac.applications, mac.ownApplications],
      apps: mac.apps,
    ).install();

    final there = '${mac.applications}/Ruddr.app';
    final verified = Process.runSync('codesign', [
      ...['--verify', '--deep', '--strict', there],
    ]);
    final marks = Process.runSync('xattr', ['-r', there]);
    expect(
      [
        verified.exitCode,
        File('$there/Contents/CodeResources').readAsStringSync(),
        '${marks.stdout}'.contains('com.apple.quarantine'),
      ],
      [0, 'the ticket', false],
    );
  }, testOn: 'mac-os');
}
