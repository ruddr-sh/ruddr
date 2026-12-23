import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/baked_changes.dart';

import 'reopen.dart';
import 'wsl.dart' show runWithin;

// Ruddr's next versions on Linux (S585; platform.md, *How people get it*):
// each downloads by itself, then Reopen turns gold, as on Windows. The app
// only looks for one: the install.sh beside it, the same one the command
// that installed it ran, downloads it, checks our signature and puts it in,
// its ruddr.build last, which InstalledApp reads.

/// The build a release brings: its commit, and its number, which orders
/// builds.
typedef ReleasedBuild = ({String build, int number});

/// Where Ruddr's next versions come from: [LinuxReleases] on Linux; a test
/// answers its own.
abstract interface class Releases {
  /// The newest release's build; null when it names none this app can read.
  Future<ReleasedBuild?> newest();

  /// Downloads the newest release, checks it, and puts it where this app is
  /// installed. One that fails leaves the version there, and says nothing.
  Future<void> bringIn();
}

/// Looks for Ruddr's next version as the app starts, then [every] 6 hours,
/// and brings it in by itself. A look that fails, as with no network, shows
/// nothing: the next one tries again.
final class NextVersions {
  NextVersions({
    required this.install,
    required this.number,
    required this.releases,
  });

  static const every = Duration(hours: 6);

  /// Where the app is installed, which names the build waiting for Reopen.
  final Install install;

  /// The running build's number.
  final int number;

  final Releases releases;

  Timer? _timer;
  Future<void>? _look;

  /// Looks now, and from now on.
  void start() {
    _timer ??= Timer.periodic(every, (_) => unawaited(look()));
    unawaited(look());
  }

  /// Looks once; one asked for while another goes on is that one.
  Future<void> look() => _look ??= _lookOnce().whenComplete(() => _look = null);

  void close() => _timer?.cancel();

  Future<void> _lookOnce() async {
    try {
      final newest = await releases.newest();
      if (newest == null || newest.number <= number) return;
      // In already, waiting for Reopen.
      if (newest.build == await install.build.first) return;
      await releases.bringIn();
    } on Exception {
      // The next look tries again.
    }
  }
}

/// The releases of our open repository, whose files keep their names, so the
/// newest one's are always at one address.
final class LinuxReleases implements Releases {
  LinuxReleases(this.folder, {String? at, this.environment})
    : at = at ?? Platform.environment['RUDDR_RELEASES'] ?? latest;

  /// Our open repository's newest release.
  static const latest =
      'https://github.com/ruddr-sh/ruddr/releases/latest/download';

  /// The file that names a release's build, as a build's own changes.json
  /// does, with its version beside.
  static const named = 'latest.json';

  /// How long the look for a release may take, a small file's.
  static const _lookWithin = Duration(minutes: 1);

  /// How long a release may take to come and go in, on a slow line too;
  /// install.sh itself ends a download that stops coming.
  static const _within = Duration(hours: 2);

  /// Where this app is installed, with its install.sh.
  final String folder;

  /// Where the newest release's files are: [latest], else where
  /// `RUDDR_RELEASES` says, as install.sh reads it.
  final String at;

  /// What install.sh runs with, a test's scratch home; else the app's own.
  final Map<String, String>? environment;

  @override
  Future<ReleasedBuild?> newest() async {
    final client = HttpClient()..connectionTimeout = _lookWithin;
    try {
      final text = await () async {
        final answer = await (await client.getUrl(
          Uri.parse('$at/$named'),
        )).close();
        if (answer.statusCode != HttpStatus.ok) return null;
        return utf8.decodeStream(answer);
      }().timeout(_lookWithin);
      if (text == null) return null;
      final baked = bakedChangesIn(text);
      final number = baked.buildNumber;
      return number == null ? null : (build: baked.build, number: number);
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> bringIn() => runWithin(
    'sh',
    ['$folder/install.sh', '--update'],
    within: _within,
    environment: {...?environment, 'RUDDR_RELEASES': at},
  );
}
