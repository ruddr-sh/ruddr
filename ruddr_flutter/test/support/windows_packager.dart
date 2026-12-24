import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `windows/package.sh` on this machine, in a checkout of its own, with
/// stand-ins for what only Windows runs: git, dart and flutter, whose build
/// makes a `ruddr.exe` that carries the server staged, makepri, and
/// makeappx, whose package lists its files.
class Packager {
  Packager._(this.root);

  /// A checkout with [server] staged as its server's archive; none for
  /// null.
  static Future<Packager> start({required String? server}) async {
    final root = await Directory.systemTemp.createTemp('package.');
    addTearDown(() => root.delete(recursive: true));
    final packager = Packager._(root.path);
    final windows = '${root.path}/ruddr_flutter/windows';
    await Directory(windows).create(recursive: true);
    await Process.run('cp', [
      '-R',
      'windows/package.sh',
      'windows/package',
      windows,
    ]);
    if (server != null) {
      await packager._write('ruddr_flutter/server/ruddr.tar.gz', server);
    }
    await packager._write('runtime/vcruntime140.dll', 'runtime');
    await packager._tool('git', 'echo 0123456789abcdef');
    await packager._tool('dart', 'echo 1300');
    await packager._tool(
      'flutter',
      'made=build/windows/x64/runner/Release\n'
          r'mkdir -p "$made"; cp -R server "$made/"; '
          r'echo "RUDDR_PACKAGE=$RUDDR_PACKAGE $*" > "$made/ruddr.exe"',
    );
    await packager._tool('makepri.exe', 'true');
    await packager._tool(
      'makeappx.exe',
      // pack /d <layout> /p <package> /o
      r'cd "$3" && find . -type f | sort > "$5"',
    );
    return packager;
  }

  final String root;

  Future<void> _write(String path, String text) async {
    final file = File('$root/$path');
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
  }

  Future<void> _tool(String name, String does) async {
    await _write('tools/$name', '#!/bin/sh\nset -e\n$does\n');
    await Process.run('chmod', ['+x', '$root/tools/$name']);
  }

  /// Makes the package of [version], with [store] as Partner Center's
  /// identity, in the script's own variables.
  Future<Packaged> make({
    required String version,
    Map<String, String> store = const {},
  }) async {
    final ran = await Process.run(
      '$root/ruddr_flutter/windows/package.sh',
      ['$root/out', version],
      environment: {
        'PATH': '$root/tools:/usr/bin:/bin',
        'WINDOWS_SDK_BIN': '$root/tools',
        'VC_RUNTIME_DIR': '$root/runtime',
        ...store,
      },
      includeParentEnvironment: false,
    );
    final package = File('$root/out/Ruddr.msix');
    final app = File('$root/out/layout/ruddr.exe');
    final manifest = File('$root/out/layout/AppxManifest.xml');
    return Packaged(
      exitCode: ran.exitCode,
      words: '${ran.stderr}'.trim(),
      files: package.existsSync() ? package.readAsLinesSync() : null,
      app: app.existsSync() ? app.readAsStringSync() : null,
      manifest: manifest.existsSync() ? manifest.readAsStringSync() : null,
    );
  }
}

/// What a run of `windows/package.sh` left.
class Packaged {
  const Packaged({
    required this.exitCode,
    required this.words,
    required this.files,
    required this.app,
    required this.manifest,
  });

  final int exitCode;

  /// What it said was wrong; empty when nothing was.
  final String words;

  /// The files the package holds, each from its root as `./ruddr.exe`; null
  /// with no package made.
  final List<String>? files;

  /// What the stand-in's build was told, which it writes as the app: whether
  /// it's the package's, then its arguments; null with none built.
  final String? app;

  /// The package's manifest; null with none written.
  final String? manifest;
}
