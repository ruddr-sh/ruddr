import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/sign_in_start.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/shell/wifi_relay.dart';
import 'package:xml/xml.dart';

import '../support/windows_packager.dart';

// The Windows app's package (A406; platform.md, *How people get it*): what
// its manifest asks of Windows and starts the app with, and what
// windows/package.sh makes of a build, with stand-ins for what only
// Windows runs. A real Windows runs it in windows/package_look.sh.

/// The manifest the package is made from, before it's filled in.
XmlDocument manifest() => XmlDocument.parse(
  File('windows/package/AppxManifest.xml').readAsStringSync(),
);

/// The one element of [document] named [name], with its prefix.
XmlElement the(XmlDocument document, String name) =>
    document.findAllElements(name).single;

void main() {
  test("Given the package's manifest, "
      'when Windows reads what it asks for, '
      'then it is full trust alone (release/p1 A).', () {
    final asked = [
      for (final capability in the(manifest(), 'Capabilities').childElements)
        capability.getAttribute('Name'),
    ];

    expect(asked, ['runFullTrust']);
  });

  test(
    "Given the package's manifest, "
    'when you sign in to Windows, '
    "then its startup task, on from the start, runs the app with the start at sign-in's flag.",
    () {
      final task = the(manifest(), 'desktop:StartupTask');
      final extension = task.parentElement!;

      expect(task.getAttribute('Enabled'), 'true');
      expect(extension.getAttribute('Executable'), 'ruddr.exe');
      expect(extension.getAttribute('uap10:Parameters'), SignInStart.flag);
    },
  );

  test(
    "Given the package's manifest, "
    "when a call's notification is clicked once the app has gone, "
    'then the class Windows makes is the one the app hears clicks with, and it starts the app.',
    () {
      final toast = the(manifest(), 'desktop:ToastNotificationActivation');
      final made = the(manifest(), 'com:Class');

      expect(
        toast.getAttribute('ToastActivatorCLSID'),
        WindowsNotifications.activator,
      );
      expect(made.getAttribute('Id'), WindowsNotifications.activator);
      expect(made.parentElement!.getAttribute('Executable'), 'ruddr.exe');
    },
  );

  test(
    "Given the package's manifest, "
    'when Windows reads the firewall rules it holds, '
    "then the one there lets a phone in to the app's own port alone, on networks marked Private and a workplace's (phone.md, From the Microsoft Store).",
    () {
      final rule = the(manifest(), 'desktop2:Rule');
      final rules = rule.parentElement!;

      expect(rules.getAttribute('Executable'), 'ruddr.exe');
      expect(
        {for (final said in rule.attributes) said.localName: said.value},
        {
          'Direction': 'in',
          'IPProtocol': 'TCP',
          'LocalPortMin': '$wifiPort',
          'LocalPortMax': '$wifiPort',
          'Profile': 'domainAndPrivate',
        },
      );
    },
  );

  group('Given a build that carries its server, and no identity named, '
      'when 1.0.0 is packaged,', () {
    late Packaged packaged;

    setUpAll(() async {
      final packager = await Packager.start(server: 'the server');
      packaged = await packager.make(version: '1.0.0');
    });

    test("then its identity is a test's, at version 1.0.0.0.", () {
      final identity = the(XmlDocument.parse(packaged.manifest!), 'Identity');

      expect(identity.getAttribute('Name'), 'Ruddr.Test');
      expect(identity.getAttribute('Publisher'), 'CN=Ruddr Test');
      expect(identity.getAttribute('Version'), '1.0.0.0');
    });

    test('then it holds the app, its server and the Visual C++ runtime.', () {
      expect(
        packaged.files,
        containsAll([
          './ruddr.exe',
          './server/ruddr.tar.gz',
          './vcruntime140.dll',
        ]),
      );
    });

    test(
      "then its app is built as the package's, which names LEMON& SOFTWARE LTDA as whose it is (windows/runner/Runner.rc).",
      () {
        expect(packaged.app, startsWith('RUDDR_PACKAGE=1 '));
      },
    );

    test('then it says the commit it was built from, and its number.', () {
      expect(
        (packaged.build, packaged.number),
        ('0123456789abcdef\n', '1300\n'),
      );
    });

    test('then it holds each image its manifest names.', () {
      final document = XmlDocument.parse(packaged.manifest!);
      final visual = the(document, 'uap:VisualElements');
      final named = [
        the(document, 'Logo').innerText,
        visual.getAttribute('Square44x44Logo')!,
        visual.getAttribute('Square150x150Logo')!,
      ];

      expect(
        packaged.files,
        containsAll([
          for (final image in named) './${image.replaceAll(r'\', '/')}',
        ]),
      );
    });
  });

  test(
    "Given Partner Center's identity, whose publisher is Lemon & Lime \"Labs\", "
    'when 1.0.0 is packaged, '
    'then the package is theirs, each name as given.',
    () async {
      final packager = await Packager.start(server: 'the server');

      final packaged = await packager.make(
        version: '1.0.0',
        store: {
          'RUDDR_STORE_NAME': '12345LemonLime.Ruddr',
          'RUDDR_STORE_PUBLISHER': 'CN=01234567-89AB-CDEF-0123-456789ABCDEF',
          'RUDDR_STORE_PUBLISHER_NAME': 'Lemon & Lime "Labs"',
        },
      );

      final document = XmlDocument.parse(packaged.manifest!);
      final identity = the(document, 'Identity');
      expect(identity.getAttribute('Name'), '12345LemonLime.Ruddr');
      expect(
        identity.getAttribute('Publisher'),
        'CN=01234567-89AB-CDEF-0123-456789ABCDEF',
      );
      expect(
        the(document, 'PublisherDisplayName').innerText,
        'Lemon & Lime "Labs"',
      );
    },
  );

  test(
    "Given Partner Center's identity with its publisher missing, "
    'when 1.0.0 is packaged, '
    "then no package is made, and it says the identity's parts go together.",
    () async {
      final packager = await Packager.start(server: 'the server');

      final packaged = await packager.make(
        version: '1.0.0',
        store: {
          'RUDDR_STORE_NAME': '12345LemonLime.Ruddr',
          'RUDDR_STORE_PUBLISHER_NAME': 'Lemon & Lime',
        },
      );

      expect(packaged.exitCode, isNot(0));
      expect(packaged.files, isNull);
      expect(
        packaged.words,
        "package.sh: Partner Center's identity is given in part: its name, its publisher and the publisher's name go together; no package was made.",
      );
    },
  );

  test(
    "Given Partner Center's identity, "
    'when 0.186.0 is packaged, '
    'then no package is made, as the Store takes no version that starts with 0.',
    () async {
      final packager = await Packager.start(server: 'the server');

      final packaged = await packager.make(
        version: '0.186.0',
        store: {
          'RUDDR_STORE_NAME': '12345LemonLime.Ruddr',
          'RUDDR_STORE_PUBLISHER': 'CN=01234567-89AB-CDEF-0123-456789ABCDEF',
          'RUDDR_STORE_PUBLISHER_NAME': 'Lemon & Lime',
        },
      );

      expect(packaged.exitCode, isNot(0));
      expect(packaged.files, isNull);
      expect(
        packaged.words,
        'package.sh: the Store takes no version that starts with 0, as 0.186.0; no package was made.',
      );
    },
  );

  group(
    "Given a build that carries its server, and a changelog whose newest release is 1.1.0, over the install 1.1.0-14,",
    () {
      late Packager packager;

      setUp(() async {
        packager = await Packager.start(
          server: 'the server',
          release: '1.1.0',
          install: '1.1.0-14',
        );
      });

      test('when 1.1.0 is packaged for that release, '
          "then the app carries the release's changes alone.", () async {
        final packaged = await packager.make(
          version: '1.1.0',
          release: '1.1.0',
        );

        expect(
          [packaged.exitCode, packaged.changes],
          [
            0,
            ['1.1.0'],
          ],
        );
      });

      test(
        'when 1.2.0 is packaged for a release 1.2.0, '
        "then no package is made, as the changelog's newest is 1.1.0.",
        () async {
          final packaged = await packager.make(
            version: '1.2.0',
            release: '1.2.0',
          );

          expect(
            (packaged.exitCode, packaged.words, packaged.files),
            (
              1,
              "package.sh: the changelog's newest release is 1.1.0, not 1.2.0; no package was made.",
              null,
            ),
          );
        },
      );

      test('when 1.1.0 is packaged for a release 1.2.0, '
          'then no package is made, naming both.', () async {
        final packaged = await packager.make(
          version: '1.1.0',
          release: '1.2.0',
        );

        expect(
          (packaged.exitCode, packaged.words, packaged.files),
          (
            1,
            "package.sh: 1.1.0 isn't the release it's for, 1.2.0; no package was made.",
            null,
          ),
        );
      });

      test('when 1.1.0 is packaged for no release, '
          "then the app carries the installs' changes.", () async {
        final packaged = await packager.make(version: '1.1.0');

        expect(
          [packaged.exitCode, packaged.changes],
          [
            0,
            ['1.1.0-14'],
          ],
        );
      });
    },
  );

  test('Given a checkout with no server staged, '
      'when 1.0.0 is packaged, '
      'then no package is made, and it says how to stage one.', () async {
    final packager = await Packager.start(server: null);

    final packaged = await packager.make(version: '1.0.0');

    expect(packaged.exitCode, isNot(0));
    expect(packaged.files, isNull);
    expect(
      packaged.words,
      'package.sh: no server is staged in ruddr_flutter/server/ (tool/stage_server.sh, in Linux or WSL); no package was made.',
    );
  });
}
