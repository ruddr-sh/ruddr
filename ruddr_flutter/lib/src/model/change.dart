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

/// The one platform a change ships on, when the commit that landed it
/// changed what that platform alone ships: the phone, Android or iOS, whose
/// apps share their code (S272, S548); Windows, macOS or Linux.
enum ChangeOnly { phone, windows, macOS, linux }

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

  /// The one platform it ships on, or null for both.
  final ChangeOnly? only;

  /// Whether it is the server's, as the server lists what it runs, marked
  /// so on its line; one that landed with the client too, which the app
  /// carries as well, is listed once, as the server's.
  final bool server;

  /// The version of the changelog that holds it, as `0.2.0`; null while
  /// its file is pending (L282).
  final String? version;

  /// Whether it ships on [platform]: one for the phone alone on Android and
  /// iOS ([isPhone]), one for Windows, macOS or Linux alone there, and any
  /// other on all.
  bool shipsOn(TargetPlatform platform) => switch (only) {
    null => true,
    ChangeOnly.phone => isPhone(platform),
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
      other.version == version;

  @override
  int get hashCode =>
      Object.hash(file, kind, text, commit, at, only, server, version);

  @override
  String toString() =>
      'Change($file, ${kind.name}, $text${server ? ', server' : ''})';
}

/// The server's build and its changes (S90, `changes.list`): the commit it
/// was installed from, empty for a bundle built without git; its number,
/// the commits in its history, which orders builds (S282), none for a
/// server from before it was baked; and its changes, the newest landing
/// first, each the server's.
@immutable
class ServerChanges {
  const ServerChanges({
    required this.build,
    this.buildNumber,
    required this.changes,
  });

  final String build;
  final int? buildNumber;
  final List<Change> changes;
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

/// The changes [json] lists, as the tool bakes them: newest landing first.
/// What isn't a list of entries reads as none, and an entry without its
/// file, type or text is left out.
List<Change> changesIn(String json) {
  final Object? read;
  try {
    read = jsonDecode(json);
  } on FormatException {
    return const [];
  }
  if (read is! List) return const [];
  return [
    for (final entry in read)
      if (entry case {
        'file': final String file,
        'type': final String type,
        'text': final String text,
      })
        Change(
          file: file,
          kind: ChangeKind.of(type),
          text: text,
          commit: entry['commit'] is String ? entry['commit'] as String : null,
          at: entry['at'] is String
              ? DateTime.tryParse(entry['at'] as String)
              : null,
          only: switch (entry['only']) {
            'phone' => ChangeOnly.phone,
            'windows' => ChangeOnly.windows,
            'macOS' => ChangeOnly.macOS,
            'linux' => ChangeOnly.linux,
            _ => null,
          },
          version: entry['version'] is String
              ? entry['version'] as String
              : null,
        ),
  ];
}

/// The newest of [versions], as semver orders them, such as `0.10.0` after
/// `0.9.2`; null with none.
String? newestVersion(Iterable<String> versions) {
  List<int> parts(String version) => [
    for (final part in version.split('.')) int.tryParse(part) ?? 0,
  ];
  int compare(String a, String b) {
    final (x, y) = (parts(a), parts(b));
    for (var i = 0; i < x.length && i < y.length; i++) {
      if (x[i] != y[i]) return x[i].compareTo(y[i]);
    }
    return x.length.compareTo(y.length);
  }

  return versions.fold<String?>(
    null,
    (newest, version) =>
        newest == null || compare(version, newest) > 0 ? version : newest,
  );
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
