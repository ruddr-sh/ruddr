import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/next_versions.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart';

import '../support/app.dart' show FakeInstall;
import '../support/linux_install.dart';
import '../support/local_servers.dart' show reachLoopback;

// Ruddr's next versions on Linux (S585; platform.md, *How people get it*:
// "Each downloads by itself, then Reopen turns gold"): the app looks as it
// starts, then every 6 hours, and what it finds goes in by install.sh, for
// Reopen to open.

/// The releases a test puts out: the [out] one, or none reached while it's
/// null; and each that the app brought in, in order.
class FakeReleases implements Releases {
  FakeReleases(this.out);

  ReleasedBuild? out;
  final broughtIn = <String>[];

  @override
  Future<ReleasedBuild?> newest() async =>
      out ?? (throw const SocketException('no network'));

  @override
  Future<void> bringIn() async => broughtIn.add(out!.build);
}

/// Starts build number [number]'s looks at [releases], the app installed
/// where [install] is, until they're closed.
NextVersions startLooks(
  FakeReleases releases, {
  required int number,
  required FakeInstall install,
}) =>
    NextVersions(install: install, number: number, releases: releases)..start();

void main() {
  group('Given b7 installed, its number 7,', () {
    late FakeInstall install;

    setUp(() => install = FakeInstall(build: 'b7'));

    testWidgets('and b8 out, '
        'when b7 starts, '
        'then b8 is brought in.', (tester) async {
      final releases = FakeReleases((build: 'b8', number: 8));

      final looks = startLooks(releases, number: 7, install: install);
      await tester.pump();
      looks.close();

      expect(releases.broughtIn, ['b8']);
    });

    testWidgets('and b7 the newest out, '
        'when b7 starts, '
        'then nothing is brought in.', (tester) async {
      final releases = FakeReleases((build: 'b7', number: 7));

      final looks = startLooks(releases, number: 7, install: install);
      await tester.pump();
      looks.close();

      expect(releases.broughtIn, isEmpty);
    });

    testWidgets('and b7 started with b7 the newest out, '
        'when b8 comes out and 6 hours have passed, '
        'then b8 is brought in.', (tester) async {
      final releases = FakeReleases((build: 'b7', number: 7));
      final looks = startLooks(releases, number: 7, install: install);
      await tester.pump();

      releases.out = (build: 'b8', number: 8);
      await tester.pump(const Duration(hours: 6));
      looks.close();

      expect(releases.broughtIn, ['b8']);
    });

    testWidgets('and b7 started with b8 out and no network, '
        'when the network is back and 6 hours have passed, '
        'then b8 is brought in.', (tester) async {
      final releases = FakeReleases(null);
      final looks = startLooks(releases, number: 7, install: install);
      await tester.pump();

      releases.out = (build: 'b8', number: 8);
      await tester.pump(const Duration(hours: 6));
      looks.close();

      expect(releases.broughtIn, ['b8']);
    });
  });

  testWidgets('Given b7 running, and b8 out and in its place already, '
      'when b7 looks, '
      'then b8 is not brought in again.', (tester) async {
    final releases = FakeReleases((build: 'b8', number: 8));

    final looks = startLooks(
      releases,
      number: 7,
      install: FakeInstall(build: 'b8'),
    );
    await tester.pump();
    looks.close();

    expect(releases.broughtIn, isEmpty);
  });

  group('Given b7 installed in a home on Linux, and b8 out on its server,', () {
    late LinuxHome linux;
    late HttpServer server;

    /// The files the server was asked for, in order.
    late List<String> asked;

    /// How much of the archive the server gives before it hangs up; all of
    /// it while null.
    int? cutAt;

    setUp(() async {
      cutAt = null;
      asked = [];
      reachLoopback();
      linux = await LinuxHome.make();
      await linux.release('b7', number: 7);
      await linux.install();
      await linux.release('b8', number: 8);
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        asked.add(request.uri.pathSegments.last);
        final bytes = File(
          '${linux.releases}${request.uri.path}',
        ).readAsBytesSync();
        final cut = request.uri.path.endsWith('.gz') ? cutAt : null;
        final response = request.response..contentLength = bytes.length;
        if (cut == null) {
          response.add(bytes);
          await response.close();
          return;
        }
        final socket = await response.detachSocket();
        socket.add(bytes.sublist(0, cut));
        await socket.flush();
        socket.destroy();
      });
    });

    /// The app installed there, as Reopen watches it.
    InstalledApp installed() => InstalledApp('${linux.app}/ruddr');

    NextVersions b7() => NextVersions(
      install: installed(),
      number: 7,
      releases: LinuxReleases(
        linux.app,
        at: 'http://127.0.0.1:${server.port}',
        environment: linux.environment(),
      ),
    );

    test('and Reopen watching b7, '
        'when b7 looks, '
        'then Reopen hears that b8 is installed.', () async {
      final builds = StreamIterator(installed().build);
      addTearDown(builds.cancel);
      await builds.moveNext();
      final watched = builds.current;

      await b7().look();
      await builds.moveNext().timeout(const Duration(seconds: 10));

      expect([watched, builds.current], ['b7', 'b8']);
    });

    test('when b7 looks and the download is cut half way, '
        'then b7 stays, whole.', () async {
      cutAt = 100;

      await b7().look();

      expect([asked, linux.builds], [contains(releaseArchive), whole('b7')]);
    });

    test('when b7 looks and the download is signed by another key, '
        'then b7 stays, whole.', () async {
      await linux.release('b8', number: 8, signedBy: 'theirs');

      await b7().look();

      expect([asked, linux.builds], [contains(releaseArchive), whole('b7')]);
    });
  });
}
