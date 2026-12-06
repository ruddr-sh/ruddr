import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform, immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/baked_changes.dart';

/// The server an app carries (S308, S282; platform.md, *The app sets up its
/// own server at its first start*): the build its `changes.json` names, and
/// that build's number. The Linux and Windows apps carry it in [folder],
/// `server/` beside the executable, as `install.sh` and the archive it
/// installs, `ruddr.tar.gz`; the Mac app's runs from the app itself, as its
/// LaunchAgent's.
@immutable
final class CarriedServer {
  const CarriedServer({required this.build, this.buildNumber, this.folder});

  /// The commit it was built from; empty for one built from a checkout
  /// without git.
  final String build;

  /// The commits in that build's history, which orders builds; none for
  /// one built without git.
  final int? buildNumber;

  /// Where its `install.sh` and `ruddr.tar.gz` are, on Linux and Windows;
  /// none on the Mac.
  final String? folder;

  @override
  bool operator ==(Object other) =>
      other is CarriedServer &&
      other.build == build &&
      other.buildNumber == buildNumber &&
      other.folder == folder;

  @override
  int get hashCode => Object.hash(build, buildNumber, folder);
}

/// The server the app carries, which `main` sets: on a Mac, a server
/// running another build is asked, once a start, to restart from the app's
/// (S309; StartupState); on Linux and Windows, a first start that finds no
/// server sets it up, and a server older than it is updated (S282). None
/// for an app that carries none, as a Debug build or one that names its
/// server.
final carriedServerProvider = Provider<CarriedServer?>((ref) => null);

/// The server the app run as [executable] on [platform] carries; null where
/// it carries none.
///
/// - **macOS:** the `Contents/Resources/server` of the app whose
///   `Contents/MacOS/<name>` [executable] is, as that bundle's
///   `config/changes.json` names it; none where that can't be read.
/// - **Linux and Windows:** `server/` beside [executable], holding
///   `install.sh` and `ruddr.tar.gz`, its build as `changes.json` beside
///   them names it: none named when that's missing, as for a build from a
///   checkout without git, or can't be read.
Future<CarriedServer?> carriedServerOf(
  String executable,
  TargetPlatform platform,
) async {
  final separator = Platform.pathSeparator;
  switch (platform) {
    case TargetPlatform.macOS:
      final contents = File(executable).parent.parent.path;
      final baked = await _bakedIn(
        '$contents/Resources/server/config/changes.json',
      );
      if (baked == null) return null;
      return CarriedServer(build: baked.build, buildNumber: baked.buildNumber);
    case TargetPlatform.linux || TargetPlatform.windows:
      final folder = '${File(executable).parent.path}${separator}server';
      for (final name in const ['install.sh', 'ruddr.tar.gz']) {
        if (!await File('$folder$separator$name').exists()) return null;
      }
      final baked = await _bakedIn('$folder${separator}changes.json');
      return CarriedServer(
        build: baked?.build ?? '',
        buildNumber: baked?.buildNumber,
        folder: folder,
      );
    case _:
      return null;
  }
}

/// The build and its number that the `changes.json` at [path] names; null
/// where it's missing or can't be read.
Future<({String build, int? buildNumber})?> _bakedIn(String path) async {
  try {
    final baked = bakedChangesIn(await File(path).readAsString());
    return (build: baked.build, buildNumber: baked.buildNumber);
  } on FileSystemException {
    return null;
  } on FormatException {
    return null;
  }
}
