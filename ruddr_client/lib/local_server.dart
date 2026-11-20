/// Where Ruddr's server on this machine keeps its data and the port it
/// serves on (S137; platform.md, What every machine needs): the one rule the
/// server writes them by, and its agents' CLI and the app's local connection
/// read them by. Apart from the client's main library, as it reads
/// `dart:io`.
library;

import 'dart:io';

/// The ports the server takes the first free one of: the API's, the
/// insights' and the web's (SPEC §14), on 127.0.0.1 alone. Serverpod's
/// defaults, 8080 to 8082, are other projects'.
const serverPorts = [8740, 8741, 8742];

/// The file in the data folder that holds the port the server serves on, a
/// number on one line.
const portFileName = 'port';

/// The data folder an installed server keeps its database, its files and
/// its port in: `ruddr` in XDG's data folder on Linux, `$XDG_DATA_HOME`
/// when it's an absolute path, else `~/.local/share`; `Ruddr` in
/// `~/Library/Application Support` on macOS ([macOS], this machine's when
/// it isn't given). Null with no home in [environment] to start from.
String? installedDataFolder(Map<String, String> environment, {bool? macOS}) {
  final home = environment['HOME'] ?? '';
  if (macOS ?? Platform.isMacOS) {
    return home.isEmpty ? null : '$home/Library/Application Support/Ruddr';
  }
  // XDG's rule: a relative path in its variable is no path.
  final data = environment['XDG_DATA_HOME'] ?? '';
  if (data.startsWith('/')) return '$data/ruddr';
  return home.isEmpty ? null : '$home/.local/share/ruddr';
}

/// The port the server in [folder] wrote it serves on; null when it wrote
/// none there, or what's there is no port.
int? portIn(String folder) {
  final String text;
  try {
    text = File('$folder/$portFileName').readAsStringSync();
  } on FileSystemException {
    return null;
  }
  final port = int.tryParse(text.trim());
  return port != null && port > 0 && port < 65536 ? port : null;
}

/// The address of Ruddr's server for a caller with [environment], ending in
/// `/`: `RUDDR_SERVER` when it's set; else the server installed on this
/// machine, at the port it wrote in its data folder
/// ([installedDataFolder]); else `http://localhost:8740/`.
String localServerAddress(Map<String, String> environment, {bool? macOS}) {
  final named = environment['RUDDR_SERVER'] ?? '';
  if (named.isNotEmpty) return named.endsWith('/') ? named : '$named/';
  final folder = installedDataFolder(environment, macOS: macOS);
  final port = (folder == null ? null : portIn(folder)) ?? serverPorts.first;
  return 'http://localhost:$port/';
}
