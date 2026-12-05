import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/baked_changes.dart';

/// The build of the server the Mac app carries (S308), which `main` sets on
/// macOS: the server running another is asked, once a start, to restart
/// from the app's (S309; StartupState). None for an app that carries none,
/// as a Debug build, one that names its server, or any but the Mac's; empty
/// for one built from a checkout without git.
final carriedServerBuildProvider = Provider<String?>((ref) => null);

/// The build of the server the Mac app run as [executable], its
/// `Contents/MacOS/<name>`, carries in its `Contents/Resources/server`, as
/// that bundle's `config/changes.json` names it; null where it carries
/// none, or that can't be read.
Future<String?> carriedServerBuild(String executable) async {
  final contents = File(executable).parent.parent.path;
  try {
    return bakedChangesIn(
      await File(
        '$contents/Resources/server/config/changes.json',
      ).readAsString(),
    ).build;
  } on FileSystemException {
    return null;
  } on FormatException {
    return null;
  }
}
