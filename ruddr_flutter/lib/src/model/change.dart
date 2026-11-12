import 'dart:convert';

import 'package:flutter/foundation.dart';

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
/// changed what that platform alone ships.
enum ChangeOnly { phone, windows }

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

  /// Whether it ships on [platform]: one for the phone alone on Android,
  /// one for Windows alone on Windows, and any other on both.
  bool shipsOn(TargetPlatform platform) => switch (only) {
    null => true,
    ChangeOnly.phone => platform == TargetPlatform.android,
    ChangeOnly.windows => platform == TargetPlatform.windows,
  };

  @override
  bool operator ==(Object other) =>
      other is Change &&
      other.file == file &&
      other.kind == kind &&
      other.text == text &&
      other.commit == commit &&
      other.at == at &&
      other.only == only;

  @override
  int get hashCode => Object.hash(file, kind, text, commit, at, only);

  @override
  String toString() => 'Change($file, ${kind.name}, $text)';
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
            _ => null,
          },
        ),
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
