import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/baked_changes.dart';

import 'programs.dart' show runWithin;
import 'reopen.dart';

// Ruddr's next versions (platform.md, *How people get it*): the app looks
// for each by itself, and Reopen turns gold once it can open it. On Linux
// (S585) the app only looks for one: the install.sh beside it, the same one
// the command that installed it ran, downloads it, checks our signature and
// puts it in, its ruddr.build last, which InstalledApp reads. On Windows it
// comes from the Microsoft Store (windows_store.dart).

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
  /// The looks of build [number], installed where [install] is, which names
  /// the build waiting for Reopen, at [releases].
  NextVersions({
    required Install install,
    required int number,
    required Releases releases,
  }) : this.by(() async {
         final newest = await releases.newest();
         if (newest == null || newest.number <= number) return;
         // In already, waiting for Reopen.
         if (newest.build == await install.build.first) return;
         await releases.bringIn();
       });

  /// The looks that go as [_bringNext] does, once each.
  NextVersions.by(this._bringNext);

  static const every = Duration(hours: 6);

  final Future<void> Function() _bringNext;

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
      await _bringNext();
    } on Exception {
      // The next look tries again.
    }
  }
}

/// Our open repository's newest release, whose files keep their names, so
/// they're always at one address.
const newestReleaseAt =
    'https://github.com/ruddr-sh/ruddr/releases/latest/download';

/// How long a look at a release may take, a small file's.
const _lookWithin = Duration(minutes: 1);

/// What the newest release's `latest.json` says, [at] the address of its
/// files, as a build's own changes.json does: its build, and the changes of
/// each release, down to the first. Null when there's none.
Future<
  ({String build, int? buildNumber, String? version, List<Object?> changes})?
>
newestRelease({required String at}) async {
  final client = HttpClient()..connectionTimeout = _lookWithin;
  try {
    final text = await () async {
      final answer = await (await client.getUrl(
        Uri.parse('$at/latest.json'),
      )).close();
      if (answer.statusCode != HttpStatus.ok) return null;
      return utf8.decodeStream(answer);
    }().timeout(_lookWithin);
    return text == null ? null : bakedChangesIn(text);
  } finally {
    client.close(force: true);
  }
}

/// Our open repository's releases, as Linux's app takes them.
final class LinuxReleases implements Releases {
  LinuxReleases(this.folder, {String? at, this.environment})
    : at = at ?? Platform.environment['RUDDR_RELEASES'] ?? newestReleaseAt;

  /// How long a release may take to come and go in, on a slow line too;
  /// install.sh itself ends a download that stops coming.
  static const _within = Duration(hours: 2);

  /// Where this app is installed, with its install.sh.
  final String folder;

  /// Where the newest release's files are: [newestReleaseAt], else where
  /// `RUDDR_RELEASES` says, as install.sh reads it.
  final String at;

  /// What install.sh runs with, a test's scratch home; else the app's own.
  final Map<String, String>? environment;

  @override
  Future<ReleasedBuild?> newest() async {
    final newest = await newestRelease(at: at);
    final number = newest?.buildNumber;
    return number == null ? null : (build: newest!.build, number: number);
  }

  @override
  Future<void> bringIn() => runWithin(
    'sh',
    ['$folder/install.sh', '--update'],
    within: _within,
    // Told to stop, it clears what it began first.
    stops: null,
    environment: {...?environment, 'RUDDR_RELEASES': at},
  );
}
