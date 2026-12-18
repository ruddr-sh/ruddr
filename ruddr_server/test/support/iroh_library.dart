/// iroh's library, as tool/build_iroh.sh builds it from the source the
/// server's lock pins, once for each version, into a folder of Ruddr's own
/// (S479; anywhere.md, The binding): the one Anywhere's tests load. A test
/// never builds it.
library;

import 'dart:io';

/// Where tool/build_iroh.sh puts the library of the iroh_quic this
/// package's lock pins: in your caches, or in those of [home], a scratch
/// home, whose caches are in its `.cache`.
String irohLibraryPath({String? home}) {
  final asked = Process.runSync(
    'tool/build_iroh.sh',
    ['--path'],
    environment: home == null
        ? null
        : {'HOME': home, 'PATH': '/usr/local/bin:/usr/bin:/bin'},
    includeParentEnvironment: home == null,
  );
  if (asked.exitCode != 0) throw StateError('${asked.stderr}');
  return (asked.stdout as String).trim();
}

/// The library this machine built ([irohLibraryPath]); fails, saying how
/// to build it, where it isn't there.
String irohLibrary() => _library;

final String _library = () {
  final path = irohLibraryPath();
  if (!File(path).existsSync()) {
    throw StateError(
      'No iroh library at $path: build it once with '
      'ruddr_server/tool/build_iroh.sh.',
    );
  }
  return path;
}();
