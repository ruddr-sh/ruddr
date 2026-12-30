import 'dart:io';

import '../../baked_changes.dart' show bakedChangesIn;
import '../../local_server.dart' show installedDataFolder;
import 'usage.dart' show cliName;

/// What `ruddr --version` prints (S952): its version, as `ruddr 0.325.0`,
/// the one Ruddr's install on this machine put it in with, which its data
/// folder keeps with the server's changes; for one run where none is
/// installed, as from a checkout, that it has none.
String versionLine(Map<String, String> environment) {
  final version = switch (installedDataFolder(environment)) {
    final folder? => _versionIn('$folder/config/changes.json'),
    null => null,
  };
  return version == null
      ? '$cliName has no version: Ruddr isn\'t installed here.'
      : '$cliName $version';
}

/// The version of the build whose changes are in the file at [path]; null
/// for none there, or one that isn't theirs.
String? _versionIn(String path) {
  try {
    return bakedChangesIn(File(path).readAsStringSync()).version;
  } on FileSystemException {
    return null;
  } on FormatException {
    return null;
  }
}
