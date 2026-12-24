import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'phone_platform.dart';

// The app's own changelog (design page 13, What's new): the entries of the
// repository's changelog.d, as `dart run tool/changelog.dart bake --for app`
// writes them into `assets/changes.json`, which a build carries.

/// What kind of change an entry is, by its type, each with its icon on the
/// page: feat is new, fix fixed, perf faster, and the rest changed.
enum ChangeKind {
  added,
  fixed,
  faster,
  changed;

  /// The kind of an entry of [type], such as `feat`.
  static ChangeKind of(String type) => switch (type) {
    'feat' => added,
    'fix' => fixed,
    'perf' => faster,
    _ => changed,
  };

  /// Its word, as a screen reader reads its icon (`aria-label`).
  String get label => switch (this) {
    added => 'New',
    fixed => 'Fixed',
    faster => 'Faster',
    changed => 'Changed',
  };
}

/// Where a change shows alone, as its entry says, or else as the commit that
/// landed it changed what one platform alone ships (S593): the phone, Android
/// or iOS, whose apps share their code (S272, S548); the desktop, each of its
/// three; Windows, macOS or Linux.
enum ChangeOnly {
  phone,
  desktop,
  windows,
  macOS,
  linux;

  /// The one a build or the server names [name]; null for none, and for one
  /// this app doesn't know, which then shows everywhere.
  static ChangeOnly? of(Object? name) =>
      values.where((only) => only.name == name).firstOrNull;
}

/// Where a release has one of its changes (changelog.md, *Releases*): among
/// its own lines, in sight and written for the people who use Ruddr, or in
/// the rest, folded under them.
enum ReleasePart { line, rest }

/// One entry of the changelog: its sentence for you, its kind, the file it
/// came from, which names it among the entries shown, and what landed it.
@immutable
class Change {
  const Change({
    required this.file,
    required this.kind,
    required this.text,
    this.commit,
    this.at,
    this.only,
    this.server = false,
    this.version,
    this.release,
    this.desktopLine = false,
  });

  /// Its file in changelog.d, such as `20261112183318-L82.md`: a file holds
  /// one unit's entries.
  final String file;

  final ChangeKind kind;

  /// Its sentence, which may mark code as Markdown does.
  final String text;

  /// The commit that landed its file, and when; null for one not landed.
  final String? commit;
  final DateTime? at;

  /// The one it shows on alone, or null for everywhere.
  final ChangeOnly? only;

  /// Whether it is the server's, as the server lists what it runs, marked
  /// so on its line; one that landed with the client too, which the app
  /// carries as well, is listed once, as the server's.
  final bool server;

  /// The version of the changelog that holds it, as `0.2.0`; null while
  /// its file is pending (L282). A release's, for one a release's build
  /// carries.
  final String? version;

  /// Where a release has it, as a release's build carries it; null for one
  /// an install of the owner's carries. It alone tells a release's build
  /// from an install's, never what a version looks like
  /// (first-release/c1).
  final ReleasePart? release;

  /// Whether it is a release's line that shows on the desktop alone, as one
  /// about keys: a phone has it first under the rest ([changesHere]).
  final bool desktopLine;

  /// Whether it shows on [platform]: one for the phone alone on Android and
  /// iOS ([isPhone]), one for the desktop alone on any other, one for
  /// Windows, macOS or Linux alone there, and any other on all.
  bool shipsOn(TargetPlatform platform) => switch (only) {
    null => true,
    ChangeOnly.phone => isPhone(platform),
    ChangeOnly.desktop => !isPhone(platform),
    ChangeOnly.windows => platform == TargetPlatform.windows,
    ChangeOnly.macOS => platform == TargetPlatform.macOS,
    ChangeOnly.linux => platform == TargetPlatform.linux,
  };

  @override
  bool operator ==(Object other) =>
      other is Change &&
      other.file == file &&
      other.kind == kind &&
      other.text == text &&
      other.commit == commit &&
      other.at == at &&
      other.only == only &&
      other.server == server &&
      other.version == version &&
      other.release == release &&
      other.desktopLine == desktopLine;

  @override
  int get hashCode => Object.hash(
    file,
    kind,
    text,
    commit,
    at,
    only,
    server,
    version,
    release,
    desktopLine,
  );

  bool get _line => release == ReleasePart.line;

  /// It in its release's rest, for a device it shows no line on.
  Change get inRest => Change(
    file: file,
    kind: kind,
    text: text,
    commit: commit,
    at: at,
    only: only,
    server: server,
    version: version,
    release: ReleasePart.rest,
    desktopLine: desktopLine,
  );

  @override
  String toString() =>
      'Change($file, ${kind.name}, $text${server ? ', server' : ''}'
      '${release == null ? '' : ', $version\'s ${release!.name}'})';
}

/// The server's build and its changes (S90, `changes.list`): the commit it
/// was installed from, empty for a bundle built without git; its number,
/// the commits in its history, which orders builds (S282), none for a
/// server from before it was baked; its version, the newest its bake holds,
/// none for a server that doesn't say it; and its changes, the newest
/// landing first, each the server's.
@immutable
class ServerChanges {
  const ServerChanges({
    required this.build,
    this.buildNumber,
    this.version,
    required this.changes,
  });

  final String build;
  final int? buildNumber;
  final String? version;
  final List<Change> changes;

  /// It with the changes that show on [platform] alone ([Change.shipsOn]).
  ServerChanges on(TargetPlatform platform) => ServerChanges(
    build: build,
    buildNumber: buildNumber,
    version: version,
    changes: [...changes.where((change) => change.shipsOn(platform))],
  );
}

/// [changes] in the order they landed, the newest first, one not landed yet
/// before them all; those that landed together, or carry no time, in the
/// order given.
List<Change> byLanding(Iterable<Change> changes) {
  final indexed = [...changes.indexed];
  indexed.sort((a, b) {
    final (i, x) = a;
    final (j, y) = b;
    final order = switch ((x.at, y.at)) {
      (null, null) => 0,
      (null, _) => -1,
      (_, null) => 1,
      (final p?, final q?) => q.compareTo(p),
    };
    return order != 0 ? order : i.compareTo(j);
  });
  return [for (final (_, change) in indexed) change];
}

/// The changes [json] lists, as the tool bakes them: newest landing first,
/// or for a release's build, its releases the newest first, each one's lines
/// as it was written, then its rest, every entry marked with which of the
/// two it is (`release`, [ReleasePart]). What isn't a list of entries reads
/// as none, and an entry without its file, type or text is left out.
List<Change> changesIn(String json) {
  try {
    return switch (jsonDecode(json)) {
      final List<Object?> entries => changesOf(entries),
      _ => const [],
    };
  } on FormatException {
    return const [];
  }
}

/// The changes [entries] are, each as the tool bakes it, as [changesIn]
/// reads them from a build's asset.
List<Change> changesOf(List<Object?> entries) => [
  for (final entry in entries)
    if (entry
        case {
              'file': final String file,
              'type': final String type,
              'text': final String text,
            } &&
            final Map<Object?, Object?> entry)
      Change(
        file: file,
        kind: ChangeKind.of(type),
        text: text,
        commit: entry['commit'] is String ? entry['commit'] as String : null,
        at: entry['at'] is String
            ? DateTime.tryParse(entry['at'] as String)
            : null,
        only: ChangeOnly.of(entry['only']),
        version: entry['version'] is String ? entry['version'] as String : null,
        release: switch (entry['release']) {
          'line' => ReleasePart.line,
          'rest' => ReleasePart.rest,
          _ => null,
        },
        desktopLine: entry['shows'] == 'desktop',
      ),
];

/// A release, what people outside get (changelog.md, *Releases*): its
/// version, and when it went out.
typedef Release = ({String version, DateTime? at});

/// The releases [changes] are of, as a release's build carries them, in
/// their order, each one's day its lines', which went out with it; none for
/// an install's. One is read whatever its changes ship on.
List<Release> releasesIn(Iterable<Change> changes) {
  final releases = <String, DateTime?>{};
  for (final change in changes) {
    if (change._line) {
      releases.putIfAbsent(change.version ?? '', () => change.at);
    }
  }
  return [
    for (final MapEntry(key: version, value: at) in releases.entries)
      (version: version, at: at),
  ];
}

/// [changes] as a device on [platform] shows them: those that ship on it,
/// in the order given, and of a release, its lines, then its rest as its
/// fold lists it. A line for the desktop alone goes first in the rest on a
/// phone, and what follows it is in the order of a build's list ([byKind]).
List<Change> changesHere(Iterable<Change> changes, TargetPlatform platform) {
  final phone = isPhone(platform);
  final installs = <Change>[];
  final releases = <String?, List<Change>>{};
  for (final change in changes) {
    if (!change.shipsOn(platform)) continue;
    if (change.release == null) {
      installs.add(change);
    } else {
      (releases[change.version] ??= []).add(change);
    }
  }
  return [
    ...installs,
    for (final release in releases.values) ...[
      ...release.where((c) => c._line && !(phone && c.desktopLine)),
      for (final change in release)
        if (change._line && phone && change.desktopLine) change.inRest,
      ...byKind(release.where((c) => !c._line)),
    ],
  ];
}

/// [changes] in the order a build's list shows them: the new first, then
/// the fixed, the faster and the rest, each kind in the order given.
List<Change> byKind(Iterable<Change> changes) => [
  for (final kind in ChangeKind.values) ...changes.where((c) => c.kind == kind),
];

/// A build this device ran: its commit, when it first ran, and the files of
/// the entries it brought, which were new to the device then. The first
/// build it ran brought all it had.
@immutable
class RanBuild {
  const RanBuild({
    required this.build,
    required this.firstRan,
    required this.files,
  });

  final String build;
  final DateTime firstRan;
  final List<String> files;

  Map<String, Object> toJson() => {
    'build': build,
    'firstRan': firstRan.toUtc().toIso8601String(),
    'files': files,
  };

  /// The build [json] keeps, or null for what can't be read as one.
  static RanBuild? fromJson(Object? json) {
    if (json case {
      'build': final String build,
      'firstRan': final String firstRan,
      'files': final List<Object?> files,
    }) {
      final at = DateTime.tryParse(firstRan);
      if (at == null) return null;
      return RanBuild(
        build: build,
        firstRan: at,
        files: [...files.whereType<String>()],
      );
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is RanBuild &&
      other.build == build &&
      other.firstRan == firstRan &&
      listEquals(other.files, files);

  @override
  int get hashCode => Object.hash(build, firstRan, Object.hashAll(files));

  @override
  String toString() => 'RanBuild($build, $firstRan, $files)';
}
